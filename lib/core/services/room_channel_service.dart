import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RoomSignal {
  /// `connected`, or one of [RoomChannelService.events].
  final String name;
  final Map<String, dynamic> data;
  const RoomSignal(this.name, [this.data = const {}]);
}

/// Live updates of a room. Only the server sends on this channel, and only
/// current members may listen, so nobody can fake a position or read along.
///
/// The map, the chat, and the lobby share one connection per room.
class RoomChannelService {
  static const events = [
    'location_update',
    'location_stopped',
    'room_changed',
    'members_changed',
    'chat_message',
    'pin_changed',
  ];

  final SupabaseClient _client = Supabase.instance.client;
  final Map<String, StreamController<RoomSignal>> _rooms = {};

  /// A `connected` signal comes after every (re)connect. Load the current data
  /// then, because updates sent while disconnected are not repeated.
  Stream<RoomSignal> watch(String roomId) =>
      (_rooms[roomId] ??= _open(roomId)).stream;

  StreamController<RoomSignal> _open(String roomId) {
    late final StreamController<RoomSignal> out;
    RealtimeChannel? channel;

    void connect() {
      final c = _client.channel(
        'room:$roomId',
        opts: const RealtimeChannelConfig(private: true),
      );
      channel = c;
      for (final event in events) {
        c.onBroadcast(
          event: event,
          callback: (message) {
            final data = message['payload'] ?? message;
            if (!out.isClosed) {
              out.add(RoomSignal(event, Map<String, dynamic>.from(data as Map)));
            }
          },
        );
      }
      c.subscribe((status, error) {
        if (error != null) debugPrint('Room channel: $status $error');
        if (status == RealtimeSubscribeStatus.subscribed && !out.isClosed) {
          out.add(const RoomSignal('connected'));
        }
      });
    }

    out = StreamController<RoomSignal>.broadcast(
      onListen: connect,
      onCancel: () {
        _rooms.remove(roomId);
        final c = channel;
        if (c != null) unawaited(_client.removeChannel(c));
        out.close();
      },
    );
    return out;
  }
}
