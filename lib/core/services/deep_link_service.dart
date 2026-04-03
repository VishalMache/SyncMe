import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import '../../features/group/bloc/group_bloc.dart';
import '../../features/room/bloc/room_bloc.dart';

class DeepLinkService {
  final GoRouter router;
  final GroupBloc groupBloc;
  final RoomBloc roomBloc;
  StreamSubscription? _sub;

  static const MethodChannel _methodChannel = MethodChannel('com.syncup.app/deeplink_methods');
  static const EventChannel _eventChannel = EventChannel('com.syncup.app/deeplink_events');

  DeepLinkService({
    required this.router,
    required this.groupBloc,
    required this.roomBloc,
  });

  Future<void> init() async {
    // 1. Handle cold start
    try {
      final initialUriStr = await _methodChannel.invokeMethod<String>('getInitialLink');
      if (initialUriStr != null) {
        _processUri(Uri.parse(initialUriStr));
      }
    } catch (e) {
      debugPrint('DeepLinkService: Failed to get initial URI: $e');
    }

    // 2. Handle warm start (app in background)
    _sub = _eventChannel.receiveBroadcastStream().listen((dynamic uriStr) {
      if (uriStr != null) {
        _processUri(Uri.parse(uriStr.toString()));
      }
    }, onError: (err) {
      debugPrint('DeepLinkService: Error receiving deep link: $err');
    });
  }

  void _processUri(Uri uri) {
    debugPrint('🔗 DEEPLINK: → ${uri.path}');

    // Ignore Supabase auth callbacks
    if (uri.host == 'login-callback') {
      debugPrint('🔗 DEEPLINK: Ignoring login-callback');
      return;
    }

    if (uri.scheme == 'com.syncup.app' && uri.host == 'join') {
      final pathSegments = uri.pathSegments;
      if (pathSegments.length >= 2) {
        final type = pathSegments[0]; // group or room
        final code = pathSegments[1];

        if (type == 'group') {
          debugPrint('🔗 DEEPLINK: Auto-joining group with code $code');
          groupBloc.add(GroupJoinByCodeRequested(code));
        } else if (type == 'room') {
          debugPrint('🔗 DEEPLINK: Auto-joining room with code $code');
          roomBloc.add(RoomJoinByCodeRequested(code));
        }
      }
    }
  }

  void dispose() {
    _sub?.cancel();
  }
}
