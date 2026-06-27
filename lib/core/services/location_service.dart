import 'dart:async';
import 'dart:collection';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import '../../features/room/repository/route_repository.dart';
import 'connectivity_service.dart';
import 'foreground_location_service.dart';
import 'hive_service.dart';
import 'permission_service.dart';
import 'nearby_service.dart';

class LocationService with WidgetsBindingObserver {
  static const _locationCacheBox = 'location_cache';
  static const _activeRoomBox = 'active_room';
  static const _foregroundIntervalSeconds = 15;
  static const _backgroundIntervalSeconds = 30;

  final SupabaseClient _client = Supabase.instance.client;
  final Battery _battery = Battery();
  final ConnectivityService _connectivityService;
  final RouteRepository _routeRepository;
  final NearbyService _nearbyService;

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
  bool _isBackground = false;
  int _cachedBatteryPct = 100;

  final Queue<Map<String, dynamic>> _offlineQueue = Queue();
  final Queue<Map<String, dynamic>> _offlineRouteQueue = Queue();
  static const _offlineRouteQueueKey = 'offline_route_queue';
  static const _offlineBroadcastQueueKey = 'offline_broadcast_queue';
  static const _maxQueueSize = 5000;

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
    required NearbyService nearbyService,
  })  : _connectivityService = connectivityService,
        _routeRepository = routeRepository,
        _nearbyService = nearbyService {
    WidgetsBinding.instance.addObserver(this);
    _loadOfflineRouteQueue();
    _loadOfflineBroadcastQueue();
    
    // Listen for connection restoration to instantly flush queues
    _connectivityService.onConnectivityChanged.listen((isConnected) {
      if (isConnected) {
        debugPrint('🌐 LOCATION: Connectivity restored, flushing queues...');
        if (_activeRoomId != null) {
          _broadcastLocation(force: true); // This flushes broadcast queue
          _appendRoutePoint(); // This flushes route queue
        } else {
          _flushOrphanedQueues();
        }
      }
    });

    // Listen for incoming P2P payloads from Nearby Connections
    _nearbyService.locationUpdates.listen((payload) {
      debugPrint('📡 LOCATION: Received P2P update from Nearby');
      // Forward to all active subscribers (MapBloc, etc.)
      for (final cb in _selfUpdateCallbacks) {
        cb(payload);
      }
    });

    // Listen for foreground task heartbeats — forces broadcast when Dart timers are throttled
    FlutterForegroundTask.addTaskDataCallback(_onReceiveTaskData);
  }

  void _onReceiveTaskData(Object data) {
    if (data == 'broadcast_ping' && _activeRoomId != null) {
      debugPrint('📡 LOCATION: foreground task ping → forcing broadcast');
      _broadcastLocation(force: true);
    }
  }

  // Flush route queue if we came online after tracking was stopped
  Future<void> _flushOrphanedQueues() async {
    if (_offlineRouteQueue.isNotEmpty) {
      debugPrint('📤 ROUTE: batch syncing ${_offlineRouteQueue.length} orphaned points');
      while (_offlineRouteQueue.isNotEmpty) {
        final p = _offlineRouteQueue.first;
        await _routeRepository.appendPoint(
          roomId: p['roomId'],
          latitude: p['latitude'],
          longitude: p['longitude'],
          isSos: p['isSos'],
        );
        _offlineRouteQueue.removeFirst();
        _saveOfflineRouteQueue();
      }
    }
    // Broadcast queue can be cleared if orphaned (no room to broadcast to)
    _offlineQueue.clear();
    _saveOfflineBroadcastQueue();
  }

  bool get isOffline => !_connectivityService.isConnected;

  void _loadOfflineRouteQueue() {
    try {
      final box = Hive.box(_locationCacheBox);
      final raw = box.get(_offlineRouteQueueKey) as List<dynamic>?;
      if (raw != null) {
        for (final item in raw) {
          _offlineRouteQueue.addLast(Map<String, dynamic>.from(item as Map));
        }
      }
    } catch (e) {
      debugPrint('⚠️ LOCATION: failed to load offline route queue → $e');
    }
  }

  void _saveOfflineRouteQueue() {
    try {
      final box = Hive.box(_locationCacheBox);
      box.put(_offlineRouteQueueKey, _offlineRouteQueue.toList());
    } catch (e) {
      debugPrint('⚠️ LOCATION: failed to save offline route queue → $e');
    }
  }

  void _loadOfflineBroadcastQueue() {
    try {
      final box = Hive.box(_locationCacheBox);
      final raw = box.get(_offlineBroadcastQueueKey) as List<dynamic>?;
      if (raw != null) {
        for (final item in raw) {
          _offlineQueue.addLast(Map<String, dynamic>.from(item as Map));
        }
      }
    } catch (e) {
      debugPrint('⚠️ LOCATION: failed to load offline broadcast queue → $e');
    }
  }

  void _saveOfflineBroadcastQueue() {
    try {
      final box = Hive.box(_locationCacheBox);
      box.put(_offlineBroadcastQueueKey, _offlineQueue.toList());
    } catch (e) {
      debugPrint('⚠️ LOCATION: failed to save offline broadcast queue → $e');
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_isBackground) {
        _isBackground = false;
        _restartBroadcastTimer();
      }
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (!_isBackground) {
        _isBackground = true;
        _restartBroadcastTimer();
      }
    } else if (state == AppLifecycleState.detached) {
      // User swiped the app away from recents.
      // Persist all queues now so nothing is lost.
      // The foreground service keeps the process alive so tracking continues.
      _saveOfflineBroadcastQueue();
      _saveOfflineRouteQueue();
      debugPrint('⚠️ LOCATION: app detached — queues persisted, tracking continues via foreground service');
    }
  }

  void _restartBroadcastTimer() {
    if (_activeRoomId == null) return;
    _broadcastTimer?.cancel();
    final interval = _isBackground ? _backgroundIntervalSeconds : _foregroundIntervalSeconds;
    debugPrint('🔄 LOCATION: switched broadcast interval to ${interval}s (isBackground: $_isBackground)');
    _broadcastTimer = Timer.periodic(
      Duration(seconds: interval),
      (_) => _broadcastLocation(),
    );
  }

  // ── 1. Request permissions ────────────────────────────────────────────────
  Future<bool> requestLocationPermissions() async {
    return await PermissionService.requestLocationPermissions();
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

    // Request battery optimization exemption + notification permission (critical for OEM phones)
    await ForegroundLocationService.requestPermissions();

    // Save refresh token so the background isolate can restore the auth session
    final session = _client.auth.currentSession;
    if (session != null) {
      await FlutterForegroundTask.saveData(key: 'sb_refresh_token', value: session.refreshToken ?? '');
    }

    // Start foreground service FIRST — passes roomId into the background isolate
    await ForegroundLocationService.startService(roomId, roomName);

    _activeRoomId = roomId;
    _displayName = displayName;
    _avatarUrl = avatarUrl;
    _isPaused = false;
    debugPrint('🔄 LOCATION: starting tracking for room $roomId');

    // Start P2P Mesh for offline tracking
    _nearbyService.startP2P(roomId, displayName ?? "User");

    // Create broadcast channel FIRST so it's ready for self-update callbacks
    _broadcastChannel = _client.channel('room:$roomId:locations');

    // Subscribe to our own broadcast channel to receive our own location updates
    // This ensures the self-pin renders on the map
    _broadcastChannel!.onBroadcast(
      event: 'location_update',
      callback: (response) {
        final data = response['payload'] as Map<String, dynamic>? ?? response;
        final userId = data['user_id'] as String?;
        // Only process our own broadcasts through this callback
        final uid = _client.auth.currentUser?.id;
        if (userId == uid) {
          debugPrint('📡 LOCATION: received self-broadcast');
          _handleSelfLocationUpdate(data);
        }
      },
    );
    _broadcastChannel!.subscribe();

    // Get initial position first so we don't wait for movement
    try {
      _lastPosition = await Geolocator.getLastKnownPosition();
      if (_lastPosition == null) {
        _lastPosition = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 5),
        );
      }
      if (_lastPosition != null) {
        _cacheLastLocation(_lastPosition!);
        debugPrint('📍 LOCATION: initial position locked');
      }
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

    // Start broadcast timer based on current app state
    _isBackground = false;
    _restartBroadcastTimer();

    // Start DB route logging timer — every 30 seconds
    _routeTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _appendRoutePoint(),
    );

    // Start battery cache timer
    _startBatteryTimer();

    // Save active room to persistent storage for app restart recovery
    _saveActiveRoom(roomId, displayName, avatarUrl);

    // Broadcast immediately on start (now channel is ready)
    await _broadcastLocation(force: true);

    // Append initial route point to DB immediately
    await _appendRoutePoint();
  }

  // ── Handle self-location update for local callbacks ───────────────────────
  void _handleSelfLocationUpdate(Map<String, dynamic> payload) {
    for (final cb in _selfUpdateCallbacks) {
      cb(payload);
    }
  }

  // ── 3. Stop tracking ──────────────────────────────────────────────────────
  Future<void> stopTracking() async {
    debugPrint('🔄 LOCATION: stopping tracking');
    _broadcastTimer?.cancel();
    _broadcastTimer = null;
    _routeTimer?.cancel();
    _routeTimer = null;
    _batteryTimer = null;
    _offlineQueue.clear();
    _saveOfflineBroadcastQueue();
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

    // Clear persisted active room
    _clearActiveRoom();

    FlutterForegroundTask.removeTaskDataCallback(_onReceiveTaskData);

    // Stop foreground service
    await ForegroundLocationService.stopService();

    // Stop P2P Mesh
    await _nearbyService.stopP2P();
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
    
    final point = {
      'roomId': _activeRoomId!,
      'latitude': _lastPosition!.latitude,
      'longitude': _lastPosition!.longitude,
      'isSos': _isSos,
    };

    if (!_connectivityService.isConnected) {
      if (_offlineRouteQueue.length >= _maxQueueSize) {
        _offlineRouteQueue.removeFirst();
      }
      _offlineRouteQueue.addLast(point);
      _saveOfflineRouteQueue();
      debugPrint('📦 ROUTE: queued offline (${_offlineRouteQueue.length} items)');
      return;
    }

    // Connected: flush offline queue first
    if (_offlineRouteQueue.isNotEmpty) {
      debugPrint('📤 ROUTE: batch syncing ${_offlineRouteQueue.length} offline points');
      while (_offlineRouteQueue.isNotEmpty) {
        final p = _offlineRouteQueue.first;
        await _routeRepository.appendPoint(
          roomId: p['roomId'],
          latitude: p['latitude'],
          longitude: p['longitude'],
          isSos: p['isSos'],
        );
        _offlineRouteQueue.removeFirst();
        _saveOfflineRouteQueue();
      }
    }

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
      if (_nearbyService.isActive) {
        // Broadcast via Nearby Connections (Mesh)
        _nearbyService.sendPayloadToAll(payload);
      }

      // Queue latest position — replace old if at capacity
      if (_offlineQueue.length >= _maxQueueSize) {
        _offlineQueue.removeFirst();
      }
      _offlineQueue.addLast(payload);
      _saveOfflineBroadcastQueue();
      debugPrint('📦 LOCATION: queued offline (${_offlineQueue.length} items)');
      return;
    }

    // Online — flush queue first
    if (_offlineQueue.isNotEmpty) {
      debugPrint('📤 LOCATION: flushing broadcast offline queue → syncing ${_offlineQueue.length} points');
      while (_offlineQueue.isNotEmpty) {
        final p = _offlineQueue.removeFirst();
        _saveOfflineBroadcastQueue();
        if (_broadcastChannel != null) {
          try {
            await _broadcastChannel!.sendBroadcastMessage(
              event: 'location_update',
              payload: p,
            );
          } catch (e) {
            debugPrint('⚠️ LOCATION: failed to send queued broadcast → $e');
          }
        }
      }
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
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;

    final data = {
      'latitude': position.latitude,
      'longitude': position.longitude,
      'accuracy': position.accuracy,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    };

    HiveService.cacheLocation(uid, data);
  }

  // ── 7. Get cached location ────────────────────────────────────────────────
  Map<String, dynamic>? getCachedLocation() {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return null;
    return HiveService.getCachedLocation(uid);
  }

  /// Get cached location for any member
  Map<String, dynamic>? getCachedMemberLocation(String userId) {
    return HiveService.getCachedLocation(userId);
  }

  // ── 8. Subscribe to other members' locations ─────────────────────────────
  RealtimeChannel subscribeToRoomLocations({
    required String roomId,
    required void Function(Map<String, dynamic> payload) onLocationUpdate,
  }) {
    debugPrint('🔄 LOCATION: subscribing to room:$roomId:locations');

    // Register this subscriber for self-broadcast delivery
    _selfUpdateCallbacks.add(onLocationUpdate);

    // Use existing broadcast channel if available, otherwise create new one
    RealtimeChannel channel;
    if (_broadcastChannel != null) {
      channel = _broadcastChannel!;
    } else {
      // Create a new channel for receiving other members' locations
      channel = _client.channel('room:$roomId:locations');
      channel.subscribe();
    }

    // Remove any existing broadcast listener to avoid duplicates, then add new one
    // We need to listen to ALL location updates (from other members AND ourselves)
    channel.onBroadcast(
      event: 'location_update',
      callback: (response) {
        final data = response['payload'] as Map<String, dynamic>? ?? response;
        final userId = data['user_id'] as String?;
        final uid = _client.auth.currentUser?.id;

        // Only notify about other members' locations through this callback
        // Self-location is handled via _selfUpdateCallbacks to avoid duplicates
        if (userId != uid) {
          debugPrint('📡 LOCATION: received update from $userId');
          // Cache member location to Hive as per TRD
          if (userId != null) {
            HiveService.cacheLocation(userId, data);
          }
          onLocationUpdate(data);
        } else {
          // This is our own broadcast - process via self callbacks
          debugPrint('📡 LOCATION: received self-broadcast via subscription');
          _handleSelfLocationUpdate(data);
        }
      },
    );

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

  // ── 10. Save active room to persistent storage ───────────────────────────
  void _saveActiveRoom(String roomId, String? displayName, String? avatarUrl) {
    try {
      final box = Hive.box(_activeRoomBox);
      box.put('room_id', roomId);
      box.put('display_name', displayName);
      box.put('avatar_url', avatarUrl);
      box.put('saved_at', DateTime.now().toUtc().toIso8601String());
      debugPrint('💾 LOCATION: saved active room $roomId to storage');
    } catch (e) {
      debugPrint('⚠️ LOCATION: failed to save active room → $e');
    }
  }

  // ── 11. Clear saved active room ───────────────────────────────────────────
  void _clearActiveRoom() {
    try {
      final box = Hive.box(_activeRoomBox);
      box.clear();
      debugPrint('💾 LOCATION: cleared active room from storage');
    } catch (e) {
      debugPrint('⚠️ LOCATION: failed to clear active room → $e');
    }
  }

  // ── 12. Get persisted active room info for restoration ───────────────────
  Map<String, dynamic>? getPersistedActiveRoom() {
    try {
      final box = Hive.box(_activeRoomBox);
      final roomId = box.get('room_id') as String?;
      if (roomId == null) return null;

      // Check if saved recently (within last 4 hours) - room may still be active
      final savedAt = box.get('saved_at');
      if (savedAt != null) {
        final savedTime = DateTime.tryParse(savedAt as String);
        if (savedTime != null) {
          final hoursSince = DateTime.now().difference(savedTime).inHours;
          if (hoursSince > 4) {
            // Room session likely expired, clear it
            _clearActiveRoom();
            return null;
          }
        }
      }

      return {
        'room_id': roomId,
        'display_name': box.get('display_name'),
        'avatar_url': box.get('avatar_url'),
        'saved_at': savedAt,
      };
    } catch (e) {
      debugPrint('⚠️ LOCATION: failed to get persisted room → $e');
      return null;
    }
  }
}