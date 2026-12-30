import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import '../../features/group/bloc/group_bloc.dart';
import '../../features/room/bloc/room_bloc.dart';

/// Joins the group or room of an opened invite link:
///
///   com.syncup.app://join/group/{code}   https://syncup.app/join/group/{code}
///   com.syncup.app://join/room/{code}    https://syncup.app/join/room/{code}
///
/// Sign-in callbacks are handled by Supabase and ignored here.
class DeepLinkService {
  final GroupBloc groupBloc;
  final RoomBloc roomBloc;
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;
  Uri? _last;
  DateTime _lastTime = DateTime(2000);

  DeepLinkService({required this.groupBloc, required this.roomBloc});

  /// Call after sign-in, because joining needs an account.
  Future<void> init() async {
    if (_sub != null) return;
    _sub = _appLinks.uriLinkStream.listen(_open,
        onError: (Object e) => debugPrint('Link could not be read: $e'));
    final initial = await _appLinks.getInitialLink();
    if (initial != null) _open(initial);
  }

  void _open(Uri uri) {
    // The link that started the app can arrive twice.
    final now = DateTime.now();
    if (uri == _last && now.difference(_lastTime).inSeconds < 5) return;
    _last = uri;
    _lastTime = now;
    switch (parseInvite(uri)) {
      case ('group', final code):
        groupBloc.add(GroupJoinByCodeRequested(code));
      case ('room', final code):
        roomBloc.add(RoomJoinByCodeRequested(code));
    }
  }

  /// Kind and code of an invite link, or null for any other link.
  static (String, String)? parseInvite(Uri uri) {
    final path = switch (uri) {
      Uri(scheme: 'com.syncup.app', host: 'join') => uri.pathSegments,
      Uri(scheme: 'https', host: 'syncup.app')
          when uri.pathSegments.firstOrNull == 'join' =>
        uri.pathSegments.skip(1).toList(),
      _ => const <String>[],
    };
    if (path.length != 2 || !{'group', 'room'}.contains(path[0])) return null;
    final code = path[1].toUpperCase();
    return RegExp(r'^[A-Z0-9]{6}$').hasMatch(code) ? (path[0], code) : null;
  }

  void dispose() => _sub?.cancel();
}
