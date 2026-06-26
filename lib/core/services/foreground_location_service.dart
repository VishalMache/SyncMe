import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../constants/supabase_constants.dart';

class ForegroundLocationService {
  // ── Initialize (call once in main.dart) ───────────────────────────────────
  static void initialize() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'syncup_location_channel',
        channelName: 'SyncUp Location',
        channelDescription: 'SyncUp is tracking your location for the trek.',
        channelImportance: NotificationChannelImportance.DEFAULT,
        priority: NotificationPriority.DEFAULT,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        // Fire every 30 seconds — enough to keep location fresh without draining battery
        eventAction: ForegroundTaskEventAction.repeat(30000),
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: false,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  // ── Start foreground service ───────────────────────────────────────────────
  // roomId and roomName are passed via savedData so the background isolate
  // can read them without needing to communicate with the UI isolate.
  static Future<void> startService(String roomId, String roomName) async {
    debugPrint('🔄 FOREGROUND: starting service for "$roomName" (room: $roomId)');

    try {
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.updateService(
          notificationTitle: 'SyncUp — $roomName',
          notificationText: 'Trekking • started',
        );
        return;
      }

      await FlutterForegroundTask.startService(
        notificationTitle: 'SyncUp — $roomName',
        notificationText: 'Trekking • started',
        callback: startCallback,
        // Pass the room data to the background isolate via savedData
        // The handler reads these in onStart
        serviceId: 256,
      );

      // Store room info in a place the background isolate can read
      await FlutterForegroundTask.saveData(key: 'room_id', value: roomId);
      await FlutterForegroundTask.saveData(key: 'room_name', value: roomName);

      debugPrint('✅ FOREGROUND: service started');
    } catch (e, stack) {
      debugPrint('❌ FOREGROUND: failed to start service: $e');
      debugPrint(stack.toString());
    }
  }

  // ── Stop foreground service ────────────────────────────────────────────────
  static Future<void> stopService() async {
    debugPrint('🔄 FOREGROUND: stopping service');
    await FlutterForegroundTask.clearAllData();
    await FlutterForegroundTask.stopService();
    debugPrint('✅ FOREGROUND: service stopped');
  }

  // ── Check if running ───────────────────────────────────────────────────────
  static Future<bool> get isRunning => FlutterForegroundTask.isRunningService;

  // ── Request permissions (Android 13+, battery optimization) ───────────────
  static Future<void> requestPermissions() async {
    final notificationPermission =
        await FlutterForegroundTask.checkNotificationPermission();

    if (notificationPermission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }

    // Explicit fallback for Android 13+ OEM phones (Oppo, OnePlus, Xiaomi etc.)
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }

    if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }
  }
}

// ── Top-level callback — runs in background isolate ───────────────────────────
@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(_LocationTaskHandler());
}

// ── Background Task Handler ────────────────────────────────────────────────────
// This runs in a SEPARATE Dart isolate that survives when the Flutter UI is gone.
// It has its own memory space — it cannot touch any UI state directly.
class _LocationTaskHandler extends TaskHandler {
  DateTime? _trekStartTime;
  String? _roomId;
  SupabaseClient? _supabase;
  bool _supabaseReady = false;
  Position? _lastPosition;

  // ── onStart: initialise everything the background isolate needs ────────────
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    _trekStartTime = DateTime.now();
    debugPrint('✅ FOREGROUND TASK: started at $timestamp');

    // 1. Read the room ID that was saved before the service started
    _roomId = await FlutterForegroundTask.getData<String>(key: 'room_id');
    debugPrint('✅ FOREGROUND TASK: room_id = $_roomId');

    // 2. Bootstrap Supabase inside this isolate
    await _initSupabase();

    // 3. Take an initial GPS fix immediately
    await _captureAndSaveLocation();
  }

  // ── onRepeatEvent: fires every 30s reliably even when app is killed ─────────
  @override
  Future<void> onRepeatEvent(DateTime timestamp) async {
    debugPrint('🔄 FOREGROUND TASK: heartbeat at $timestamp');

    // Capture GPS and write to Supabase route_logs
    await _captureAndSaveLocation();

    // Update the notification with elapsed time
    _updateNotification();

    // Also ping the UI isolate (only does something if the app is open)
    FlutterForegroundTask.sendDataToMain('broadcast_ping');
  }

  // ── onDestroy: called when the service is explicitly stopped ────────────────
  @override
  Future<void> onDestroy(DateTime timestamp) async {
    debugPrint('🛑 FOREGROUND TASK: destroyed at $timestamp');
    _supabase = null;
    _supabaseReady = false;
  }

  // ── Private helpers ──────────────────────────────────────────────────────────

  Future<void> _initSupabase() async {
    try {
      // Try to load .env (may not be present in production — that's fine)
      try {
        await dotenv.load(fileName: '.env');
      } catch (_) {}

      // Try to reuse an already-initialized instance in this isolate
      try {
        _supabase = Supabase.instance.client;
        _supabaseReady = true;
        debugPrint('✅ FOREGROUND TASK: Supabase already ready');
        return;
      } catch (_) {
        // Not yet initialized in this isolate — initialize it now
      }

      await Supabase.initialize(
        url: SupabaseConstants.supabaseUrl,
        anonKey: SupabaseConstants.supabaseAnonKey,
      );
      _supabase = Supabase.instance.client;

      // Use the refresh token to restore a fresh authenticated session
      final refreshToken = await FlutterForegroundTask.getData<String>(key: 'sb_refresh_token');
      if (refreshToken != null && refreshToken.isNotEmpty) {
        try {
          await _supabase!.auth.setSession(refreshToken);
          debugPrint('✅ FOREGROUND TASK: auth session restored via refresh token');
        } catch (e) {
          debugPrint('⚠️ FOREGROUND TASK: could not restore session: $e');
        }
      }

      _supabaseReady = _supabase?.auth.currentUser != null;
      if (_supabaseReady) {
        debugPrint('✅ FOREGROUND TASK: Supabase initialized and authenticated as ${_supabase!.auth.currentUser!.id}');
      } else {
        debugPrint('⚠️ FOREGROUND TASK: Supabase initialized but NOT authenticated');
      }
    } catch (e) {
      debugPrint('❌ FOREGROUND TASK: Supabase init failed: $e');
      _supabaseReady = false;
    }
  }

  Future<void> _captureAndSaveLocation() async {
    if (_roomId == null) {
      _roomId = await FlutterForegroundTask.getData<String>(key: 'room_id');
    }
    if (_roomId == null) {
      debugPrint('⚠️ FOREGROUND TASK: no room_id, skipping GPS capture');
      return;
    }

    // Make sure Supabase is up
    if (!_supabaseReady) {
      await _initSupabase();
      if (!_supabaseReady) return;
    }

    final uid = _supabase?.auth.currentUser?.id;
    if (uid == null) {
      debugPrint('⚠️ FOREGROUND TASK: not authenticated, skipping GPS capture');
      return;
    }

    try {
      // Get current GPS position
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      ).catchError((_) async {
        // Fallback to last known if getCurrentPosition times out
        return await Geolocator.getLastKnownPosition() ?? _lastPosition;
      });

      if (position == null) {
        debugPrint('⚠️ FOREGROUND TASK: could not get position');
        return;
      }

      _lastPosition = position;

      final point = {
        'lat': position.latitude,
        'lng': position.longitude,
        'ts': DateTime.now().toUtc().toIso8601String(),
        'sos': false,
      };

      await _supabase!.rpc('append_route_point', params: {
        'p_room_id': _roomId,
        'p_user_id': uid,
        'p_point': point,
      });

      debugPrint(
        '📍 FOREGROUND TASK: saved GPS point '
        '${position.latitude}, ${position.longitude}',
      );
    } catch (e) {
      debugPrint('❌ FOREGROUND TASK: GPS/DB error: $e');
    }
  }

  void _updateNotification() {
    final nowLocal = DateTime.now();
    String elapsedStr = '';
    if (_trekStartTime != null) {
      final elapsed = nowLocal.difference(_trekStartTime!);
      if (elapsed.inHours > 0) {
        elapsedStr = '${elapsed.inHours}h ${elapsed.inMinutes % 60}m elapsed';
      } else if (elapsed.inMinutes > 0) {
        elapsedStr = '${elapsed.inMinutes}m elapsed';
      } else {
        elapsedStr = '< 1m elapsed';
      }
    }
    final timeStr =
        '${nowLocal.hour.toString().padLeft(2, '0')}:${nowLocal.minute.toString().padLeft(2, '0')}';

    FlutterForegroundTask.updateService(
      notificationText: 'Trekking • $elapsedStr • $timeStr',
    );
  }
}