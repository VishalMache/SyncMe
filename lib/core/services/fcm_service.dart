import 'dart:async';
import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Push notifications. When the app is closed, Android shows them itself. This
/// class shows them while the app is open and reacts to taps.
class FcmService {
  // The server uses these channel ids, see supabase/functions/_shared/fcm.ts.
  static const _sos = AndroidNotificationChannel(
    'syncme_sos',
    'SOS alerts',
    description: 'A group member needs help',
    importance: Importance.max,
  );
  static const _general = AndroidNotificationChannel(
    'syncme_general',
    'Chat and trips',
    description: 'Messages from your group',
    importance: Importance.high,
  );

  final _messaging = FirebaseMessaging.instance;
  final _local = FlutterLocalNotificationsPlugin();
  final List<StreamSubscription> _subs = [];

  /// Called with the push data when the user taps a notification.
  final void Function(Map<String, dynamic> data) onOpen;

  /// Room whose chat is on screen. Its messages need no notification.
  String? openChatRoom;

  FcmService({required this.onOpen});

  Future<void> init() async {
    await _local.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload != null) onOpen(jsonDecode(r.payload!));
      },
    );
    final android = _local.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(_sos);
    await android?.createNotificationChannel(_general);

    _subs.add(FirebaseMessaging.onMessage.listen(_show));
    _subs.add(
        FirebaseMessaging.onMessageOpenedApp.listen((m) => onOpen(m.data)));
    _subs.add(_messaging.onTokenRefresh.listen(_register));
  }

  /// Call after sign-in: asks for permission and handles the tap that
  /// launched the app.
  Future<void> onSignedIn() async {
    try {
      await _messaging.requestPermission();
      final token = await _messaging.getToken();
      if (token != null) await _register(token);
    } catch (e) {
      debugPrint('Push is not available yet: $e');
    }
    final launch = await _messaging.getInitialMessage();
    if (launch != null) {
      onOpen(launch.data);
      return;
    }
    final local = await _local.getNotificationAppLaunchDetails();
    final payload = local?.notificationResponse?.payload;
    if (local?.didNotificationLaunchApp == true && payload != null) {
      onOpen(jsonDecode(payload));
    }
  }

  Future<void> _register(String token) async {
    final client = Supabase.instance.client;
    if (client.auth.currentUser == null) return;
    try {
      await client.rpc('register_device', params: {'p_token': token});
    } catch (e) {
      debugPrint('Push token was not saved: $e');
    }
  }

  /// Call before sign-out, so the next user does not get these messages.
  Future<void> unregister() async {
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        await Supabase.instance.client
            .rpc('unregister_device', params: {'p_token': token});
      }
    } catch (e) {
      debugPrint('Push token was not removed on the server: $e');
    }
    try {
      await _messaging.deleteToken(); // Works even if the server call failed.
    } catch (_) {}
  }

  Future<void> _show(RemoteMessage message) async {
    final data = message.data;
    if (data['type'] == 'chat' && data['room_id'] == openChatRoom) return;
    final channel = data['type'] == 'sos_alert' ? _sos : _general;
    // An all-clear replaces the alert it belongs to.
    final tag = data['sos_event_id'] ?? data['room_id'] ?? message.messageId;
    await _local.show(
      tag.hashCode & 0x7fffffff,
      message.notification?.title ?? 'SyncMe',
      message.notification?.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: channel.importance,
          priority: channel == _sos ? Priority.max : Priority.high,
          category: channel == _sos
              ? AndroidNotificationCategory.alarm
              : AndroidNotificationCategory.message,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: jsonEncode(data),
    );
  }

  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
  }
}
