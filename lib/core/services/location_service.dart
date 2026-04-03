import 'dart:async';
import 'dart:collection';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/room/repository/route_repository.dart';
import 'connectivity_service.dart';
import 'foreground_location_service.dart';

class LocationService {
  static const _locationCacheBox = 'location_cache';
  static const _broadcastIntervalSeconds = 15;

  final SupabaseClient _client = Supabase.instance.client;
  final Battery _battery = Battery();
  final ConnectivityService _connectivityService;
  final RouteRepository _routeRepository;

  StreamSubscription<Position>? _positionSub;
  Timer? _broadcastTimer;
  Timer? _routeTimer;
  Timer? _batteryTimer;
  Position? _lastPosition;
  Position? _lastBroadcastPosition;
  static const double _minBroadcastDistanceMeters = 5.0;
  String? _activeRoomId;
  String? _displayName;
  String? _avatarUrl;
  bool _isPaused = false;
  bool _isSos = false;
  int _cachedBatteryPct = 100;

  final Queue<Map<String, dynamic>> _offlineQueue = Queue();
  static const _maxQueueSize = 50;

  RealtimeChannel? _broadcastChannel;

  /// All active location-update subscribers — called after each self-broadcast
  /// so every listener (MapBloc, LocationBloc) gets the own-user payload.
  final List<void Function(Map<String, dynamic>)> _selfUpdateCallbacks = [];

  /// Set by the UI layer to receive marker tap events with the tapped userId.
  void Function(String userId)? onMarkerTap;

  /// Set by the UI layer to receive pin tap events with the tapped pinId.
  void Function(String pinId)? onPinTap;

  LocationService({
    required ConnectivityService connectivityService,
    required RouteRepository routeRepository,
  })  : _connectivityService = connectivityService,
        _routeRepository = routeRepository;

  // ── 1. Request permissions ────────────────────────────────────────────────
  Future<bool> requestLocationPermissions() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      debugPrint('❌ LOCATION: service disabled');
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        debugPrint('❌ LOCATION: permission denied');
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      debugPrint('❌ LOCATION: permission permanently denied');
      return false;
    }

    debugPrint('✅ LOCATION: permission granted → $permission');
    return true;
  }

  // ── 2. Start tracking ─────────────────────────────────────────────────────
  Future<void> startTracking(String roomId, {String roomName = 'Room', String? displayName, String? avatarUrl}) async {
    if (_activeRoomId == roomId) {
      debugPrint('⚠️ LOCATION: already tracking room $roomId');
      return;
    }

    final hasPermission = await requestLocationPermissions();
    if (!hasPermission) {
      throw Exception('Location permission not granted');
    }

    // Start foreground service FIRST
    await ForegroundLocationService.startService(roomName);

    _activeRoomId = roomId;
    _displayName = displayName;
    _avatarUrl = avatarUrl;
    _isPaused = false;
    debugPrint('🔄 LOCATION: starting tracking for room $roomId');

    // Get initial position first so we don't wait for movement
    try {
      _lastPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      _cacheLastLocation(_lastPosition!);
      debugPrint('📍 LOCATION: initial position locked');
    } catch (e) {
      debugPrint('⚠️ LOCATION: fetch initial position failed: $e');
    }

    // Start position stream with distance filter
    final locationSettings = AndroidSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5, // meters — only emit if moved 5m
      intervalDuration: const Duration(seconds: 5),
    );

    _positionSub = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen(
      (position) {
        _lastPosition = position;
        _cacheLastLocation(position);
        debugPrint(
          '📍 LOCATION: ${position.latitude}, ${position.longitude} '
          '±${position.accuracy.toStringAsFixed(1)}m',
        );
      },
      onError: (e) {
        debugPrint('❌ LOCATION: stream error → $e');
      },
    );

    // Start broadcast timer — every 15 seconds
    _broadcastTimer = Timer.periodic(
      const Duration(seconds: _broadcastIntervalSeconds),
      (_) => _broadcastLocation(),
    );

    // Start DB route logging timer — every 30 seconds
    _routeTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _appendRoutePoint(),
    );

    // Start battery cache timer
    _startBatteryTimer();

    // Create ONE channel instance used for both send and receive
    _broadcastChannel = _client.channel('room:$roomId:locations');
    _broadcastChannel!.subscribe();

    // Broadcast immediately on start
    await _broadcastLocation(force: true);
  }

  // ── 3. Stop tracking ──────────────────────────────────────────────────────
  Future<void> stopTracking() async {
    debugPrint('🔄 LOCATION: stopping tracking');
    _broadcastTimer?.cancel();
    _broadcastTimer = null;
    _routeTimer?.cancel();
    _routeTimer = null;
    _batteryTimer?.cancel();
    _batteryTimer = null;
    _offlineQueue.clear();
    await _positionSub?.cancel();
    _positionSub = null;
    _activeRoomId = null;
    _displayName = null;
    _avatarUrl = null;
    _lastPosition = null;
    _lastBroadcastPosition = null;
    _isPaused = false;
    _isSos = false;

    if (_broadcastChannel != null) {
      _client.removeChannel(_broadcastChannel!);
      _broadcastChannel = null;
    }

    // Clear self-update listeners
    _selfUpdateCallbacks.clear();

    // Stop foreground service
    await ForegroundLocationService.stopService();
  }

  // ── 4. Pause / resume ─────────────────────────────────────────────────────
  void pauseTracking() {
    _isPaused = true;
    _positionSub?.pause();
    debugPrint('⏸ LOCATION: paused (GPS stream frozen)');
    _broadcastLocation(force: true); // broadcast paused state immediately
  }

  void resumeTracking() {
    _isPaused = false;
    _positionSub?.resume();
    debugPrint('▶️ LOCATION: resumed (GPS stream active)');
    _broadcastLocation(force: true); // broadcast resumed state immediately
  }

  // ── 4b. SOS ───────────────────────────────────────────────────────────────
  void startSos() {
    _isSos = true;
    debugPrint('🚨 LOCATION: SOS started');
    _broadcastLocation(force: true);
  }

  void stopSos() {
    _isSos = false;
    debugPrint('🚨 LOCATION: SOS stopped');
    _broadcastLocation(force: true);
  }

  // ── 4c. Force immediate broadcast ────────────────────────────────────────
  Future<void> broadcastNow() => _broadcastLocation(force: true);

  // ── 4d. Battery timer ───────────────────────────────────────────────────
  void _startBatteryTimer() {
    _batteryTimer?.cancel();
    _batteryTimer = Timer.periodic(const Duration(seconds: 60), (_) async {
      _cachedBatteryPct = await _battery.batteryLevel;
    });
    // Initial read
    _battery.batteryLevel.then((v) => _cachedBatteryPct = v);
  }

  // ── 4e. DB Route appending ──────────────────────────────────────────────
  Future<void> _appendRoutePoint() async {
    if (_isPaused || _lastPosition == null || _activeRoomId == null) return;
    
    await _routeRepository.appendPoint(
      roomId: _activeRoomId!,
      latitude: _lastPosition!.latitude,
      longitude: _lastPosition!.longitude,
      isSos: _isSos,
    );
  }

  // ── 5. Broadcast location via Supabase Broadcast ─────────────────────────
  Future<void> _broadcastLocation({bool force = false}) async {
    if (_activeRoomId == null) return;
    if (_lastPosition == null) {
      debugPrint('⚠️ LOCATION: no position yet — skipping broadcast');
      return;
    }

    // Optimization: Skip broadcast if stationary and not forced
    if (!force && _lastBroadcastPosition != null) {
      final distance = Geolocator.distanceBetween(
        _lastBroadcastPosition!.latitude,
        _lastBroadcastPosition!.longitude,
        _lastPosition!.latitude,
        _lastPosition!.longitude,
      );

      if (distance < _minBroadcastDistanceMeters) {
        debugPrint(
          '📡 LOCATION: skipping broadcast (stationary, moved ${distance.toStringAsFixed(1)}m)',
        );
        return;
      }
    }

    final uid = _client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) return;

    final payload = {
      'user_id': uid,
      'latitude': _lastPosition!.latitude,
      'longitude': _lastPosition!.longitude,
      'accuracy': _lastPosition!.accuracy,
      'battery_pct': _cachedBatteryPct,
      'is_paused': _isPaused,
      'is_sos': _isSos,
      'display_name': _displayName,
      'avatar_url': _avatarUrl,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    };

    if (!_connectivityService.isConnected) {
      // Queue latest position — replace old if at capacity
      if (_offlineQueue.length >= _maxQueueSize) {
        _offlineQueue.removeFirst();
      }
      _offlineQueue.addLast(payload);
      debugPrint('📦 LOCATION: queued offline (${_offlineQueue.length} items)');
      return;
    }

    // Online — flush queue first (send only latest point)
    if (_offlineQueue.isNotEmpty) {
      debugPrint('📤 LOCATION: flushing offline queue → sending latest point');
      _offlineQueue.clear(); // discard old points, send only current
    }

    try {
      if (_broadcastChannel != null) {
        await _broadcastChannel!.sendBroadcastMessage(
          event: 'location_update',
          payload: payload,
        );
      }

      // Self-inject: Supabase does not echo own broadcasts back, so notify
      // all local subscribers directly so the self-pin renders on the map.
      for (final cb in _selfUpdateCallbacks) {
        cb(payload);
      }

      _lastBroadcastPosition = _lastPosition;
      debugPrint('📡 LOCATION: broadcast sent → uid=$uid');
    } catch (e) {
      debugPrint('❌ LOCATION: broadcast failed → $e');
    }
  }

  // ── 6. Cache last location to Hive ────────────────────────────────────────
  void _cacheLastLocation(Position position) {
    try {
      final box = Hive.box(_locationCacheBox);
      box.put('last_lat', position.latitude);
      box.put('last_lng', position.longitude);
      box.put('last_accuracy', position.accuracy);
      box.put('last_timestamp', DateTime.now().toUtc().toIso8601String());
    } catch (e) {
      debugPrint('⚠️ LOCATION: cache write failed → $e');
    }
  }

  // ── 7. Get cached location ────────────────────────────────────────────────
  Map<String, dynamic>? getCachedLocation() {
    try {
      final box = Hive.box(_locationCacheBox);
      final lat = box.get('last_lat');
      final lng = box.get('last_lng');
      if (lat == null || lng == null) return null;
      return {
        'latitude': lat,
        'longitude': lng,
        'accuracy': box.get('last_accuracy', defaultValue: 0.0),
        'timestamp': box.get('last_timestamp'),
      };
    } catch (e) {
      return null;
    }
  }

  // ── 8. Subscribe to other members' locations ─────────────────────────────
  RealtimeChannel subscribeToRoomLocations({
    required String roomId,
    required void Function(Map<String, dynamic> payload) onLocationUpdate,
  }) {
    debugPrint('🔄 LOCATION: subscribing to room:$roomId:locations');

    // Register this subscriber for self-broadcast delivery
    _selfUpdateCallbacks.add(onLocationUpdate);

    final channel = _broadcastChannel ?? _client.channel('room:$roomId:locations');
    
    channel.onBroadcast(
      event: 'location_update',
      callback: (response) {
        final data = response['payload'] as Map<String, dynamic>? ?? response;
        debugPrint('📡 LOCATION: received update from ${data['user_id']}');
        onLocationUpdate(data);
      },
    );

    if (_broadcastChannel == null) {
      channel.subscribe();
    }

    return channel;
  }

  void unsubscribeFromRoom(RealtimeChannel channel) {
    if (_broadcastChannel != null && _broadcastChannel == channel) {
      // Don't close the shared channel; just clear all self-update callbacks
      _selfUpdateCallbacks.clear();
      return;
    }
    _client.removeChannel(channel);
  }

  // ── 9. Is tracking active ─────────────────────────────────────────────────
  bool get isTracking => _activeRoomId != null;
  String? get activeRoomId => _activeRoomId;
  Position? get lastPosition => _lastPosition;
}