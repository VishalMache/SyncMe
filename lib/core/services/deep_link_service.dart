import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import '../../features/group/bloc/group_bloc.dart';
import '../../features/room/bloc/room_bloc.dart';

/// Handles incoming deep links for group invites and room joins.
///
/// Supports TWO URI formats:
/// 1. Custom scheme:  com.syncup.app://join/group/{code}
///                    com.syncup.app://join/room/{code}
/// 2. App Links:      https://syncup.app/join/group/{token}
///                    https://syncup.app/join/room/{token}
///
/// Auth callbacks (com.syncup.app://login-callback/) are ignored here
/// because Supabase's internal handler already processes them.
class DeepLinkService {
  final GoRouter router;
  final GroupBloc groupBloc;
  final RoomBloc roomBloc;

  late final AppLinks _appLinks;
  StreamSubscription<Uri>? _sub;

  DeepLinkService({
    required this.router,
    required this.groupBloc,
    required this.roomBloc,
  }) {
    _appLinks = AppLinks();
  }

  /// Initialize deep link handling for both cold-start and warm-start scenarios.
  Future<void> init() async {
    // 1. Handle cold start — app was launched by tapping a deep link
    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        debugPrint('🔗 DEEPLINK: cold start → $initialUri');
        _processUri(initialUri);
      }
    } catch (e) {
      debugPrint('⚠️ DEEPLINK: failed to get initial link → $e');
    }

    // 2. Handle warm start — app is already running (background/foreground)
    _sub = _appLinks.uriLinkStream.listen(
      (Uri uri) {
        debugPrint('🔗 DEEPLINK: warm start → $uri');
        _processUri(uri);
      },
      onError: (err) {
        debugPrint('⚠️ DEEPLINK: stream error → $err');
      },
    );
  }

  /// Route the incoming URI to the correct Bloc action.
  void _processUri(Uri uri) {
    debugPrint('🔗 DEEPLINK: processing → scheme=${uri.scheme} '
        'host=${uri.host} path=${uri.path} '
        'segments=${uri.pathSegments}');

    // ── Ignore Supabase auth callbacks ──────────────────────────────────
    // com.syncup.app://login-callback/  — handled by Supabase SDK internally
    if (uri.host == 'login-callback') {
      debugPrint('🔗 DEEPLINK: ignoring login-callback (handled by Supabase)');
      return;
    }

    // ── Custom scheme: com.syncup.app://join/{type}/{code} ──────────────
    if (uri.scheme == 'com.syncup.app' && uri.host == 'join') {
      final segments = uri.pathSegments;
      if (segments.length >= 2) {
        _handleJoin(type: segments[0], value: segments[1]);
      }
      return;
    }

    // ── App Links: https://syncup.app/join/{type}/{token} ───────────────
    if ((uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host == 'syncup.app') {
      final segments = uri.pathSegments;
      // Expected: ['join', 'group', '{token}'] or ['join', 'room', '{token}']
      if (segments.length >= 3 && segments[0] == 'join') {
        _handleJoin(type: segments[1], value: segments[2]);
      }
      return;
    }

    debugPrint('🔗 DEEPLINK: unrecognised URI — ignoring');
  }

  /// Dispatch a group or room join action via the appropriate Bloc.
  void _handleJoin({required String type, required String value}) {
    if (type == 'group') {
      debugPrint('🔗 DEEPLINK: auto-joining group → $value');
      groupBloc.add(GroupJoinByCodeRequested(value));
    } else if (type == 'room') {
      debugPrint('🔗 DEEPLINK: auto-joining room → $value');
      roomBloc.add(RoomJoinByCodeRequested(value));
    } else {
      debugPrint('🔗 DEEPLINK: unknown join type "$type" — ignoring');
    }
  }

  void dispose() {
    _sub?.cancel();
  }
}
