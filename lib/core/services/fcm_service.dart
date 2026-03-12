import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class FcmService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _sosChannel =
      AndroidNotificationChannel(
    'syncup_sos_channel',
    'SOS Alerts',
    description: 'Emergency SOS alerts from group members',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel _generalChannel =
      AndroidNotificationChannel(
    'syncup_general_channel',
    'Room & Chat Notifications',
    description: 'Room events and chat message alerts',
    importance: Importance.high,
  );

  // ── Init ────────────────────────────────────────────────────────────────
  static Future<void> init() async {
    // Create notification channels (Android 8+)
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_sosChannel);

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_generalChannel);

    // Init local notifications
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _localNotifications.initialize(initSettings);

    // Foreground message display on Android
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // Listen to foreground FCM messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
  }

  // ── Request permission + get token ───────────────────────────────────────
  static Future<String?> requestPermissionAndGetToken() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      criticalAlert: true, // iOS only — for SOS
    );

    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      return null;
    }

    final token = await _messaging.getToken();
    return token;
  }

  // ── Foreground message handler ───────────────────────────────────────────
  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final data = message.data;
    final isSos = data['type'] == 'sos_alert';

    await _localNotifications.show(
      message.hashCode,
      message.notification?.title ?? 'SyncUp',
      message.notification?.body ?? '',
      NotificationDetails(
        android: AndroidNotificationDetails(
          isSos ? _sosChannel.id : _generalChannel.id,
          isSos ? _sosChannel.name : _generalChannel.name,
          importance: isSos ? Importance.max : Importance.high,
          priority: isSos ? Priority.max : Priority.high,
          fullScreenIntent: isSos, // SOS shows over lock screen
        ),
      ),
    );
  }
}