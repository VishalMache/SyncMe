import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

class ForegroundLocationService {

  // ── Initialize (call once in main.dart or app.dart) ──────────────────────
  static void initialize() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'syncup_location_channel',
        channelName: 'SyncMe Location',
        channelDescription: 'SyncMe is sharing your location with the group.',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(15000),
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: false,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  // ── Start foreground service ──────────────────────────────────────────────
  static Future<void> startService(String roomName) async {
    debugPrint('🔄 FOREGROUND: starting service for "$roomName"');

    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.updateService(
        notificationTitle: 'SyncUp — $roomName',
        notificationText: 'Location sharing active',
      );
      return;
    }

    await FlutterForegroundTask.startService(
      notificationTitle: 'SyncUp — $roomName',
      notificationText: 'Location sharing active',
      callback: startCallback,
    );

    debugPrint('✅ FOREGROUND: service started');
  }

  // ── Stop foreground service ───────────────────────────────────────────────
  static Future<void> stopService() async {
    debugPrint('🔄 FOREGROUND: stopping service');
    await FlutterForegroundTask.stopService();
    debugPrint('✅ FOREGROUND: service stopped');
  }

  // ── Check if running ──────────────────────────────────────────────────────
  static Future<bool> get isRunning =>
      FlutterForegroundTask.isRunningService;

  // ── Request battery optimization exemption (Android) ─────────────────────
  static Future<void> requestPermissions() async {
    final NotificationPermission notificationPermission =
        await FlutterForegroundTask.checkNotificationPermission();

    if (notificationPermission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }

    if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }
  }
}

// ── Top-level callback — required by flutter_foreground_task ─────────────────
@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(_LocationTaskHandler());
}

class _LocationTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    debugPrint('✅ FOREGROUND TASK: started at $timestamp');
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // This fires reliably every 15s even when Dart timers are throttled.
    // Send a ping to the main isolate to force a location broadcast.
    FlutterForegroundTask.sendDataToMain('broadcast_ping');

    // Update the notification timestamp so users know it's still alive
    FlutterForegroundTask.updateService(
      notificationText: 'Location sharing active • ${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}',
    );

    debugPrint('🔄 FOREGROUND TASK: heartbeat at $timestamp');
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {
    debugPrint('✅ FOREGROUND TASK: destroyed at $timestamp');
  }
}