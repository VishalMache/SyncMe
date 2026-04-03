import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../model/shared_pin_model.dart';

class PinRepository {
  final SupabaseClient _client = Supabase.instance.client;

  String get _uid {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw Exception('User not authenticated');
    return uid;
  }

  // ── 1. Fetch all active pins for a room ───────────────────────────────────
  Future<List<SharedPinModel>> getPins(String roomId) async {
    final response = await _client
        .from('shared_pins')
        .select()
        .eq('room_id', roomId)
        .eq('is_active', true)
        .order('created_at', ascending: true);

    return response.map<SharedPinModel>((r) => SharedPinModel.fromJson(r)).toList();
  }

  // ── 2. Drop a pin ─────────────────────────────────────────────────────────
  Future<SharedPinModel> dropPin({
    required String roomId,
    required String type,
    required String label,
    String? note,
    required double latitude,
    required double longitude,
  }) async {
    debugPrint('📍 PIN: dropping $type pin "$label" in $roomId');

    final response = await _client.from('shared_pins').insert({
      'room_id': roomId,
      'creator_id': _uid,
      'type': type,
      'label': label,
      'note': note,
      'latitude': latitude,
      'longitude': longitude,
      'is_active': true,
    }).select().single();

    final pin = SharedPinModel.fromJson(response);

    // Broadcast to other room members
    try {
      await _client.channel('room:$roomId:pins').sendBroadcastMessage(
        event: 'pin_action',
        payload: {
          'action': 'add',
          ...response,
        },
      );
    } catch (e) {
      debugPrint('⚠️ PIN: broadcast failed → $e');
    }

    debugPrint('✅ PIN: dropped → ${pin.id}');
    return pin;
  }

  // ── 3. Remove a pin (soft delete) ────────────────────────────────────────
  Future<void> removePin(String pinId, String roomId) async {
    debugPrint('🗑️ PIN: removing $pinId');

    await _client
        .from('shared_pins')
        .update({'is_active': false})
        .eq('id', pinId);

    // Broadcast removal
    try {
      await _client.channel('room:$roomId:pins').sendBroadcastMessage(
        event: 'pin_action',
        payload: {
          'action': 'remove',
          'id': pinId,
        },
      );
    } catch (e) {
      debugPrint('⚠️ PIN: remove broadcast failed → $e');
    }

    debugPrint('✅ PIN: removed → $pinId');
  }

  // ── 4. Subscribe to live pin actions ─────────────────────────────────────
  RealtimeChannel subscribeToRoomPins({
    required String roomId,
    required void Function(SharedPinModel) onAdd,
    required void Function(String pinId) onRemove,
  }) {
    debugPrint('🔄 PIN: subscribing to room:$roomId:pins');

    final channel = _client.channel('room:$roomId:pins');

    channel.onBroadcast(
      event: 'pin_action',
      callback: (response) {
        final data = response['payload'] as Map<String, dynamic>? ?? response;
        final action = data['action'] as String?;
        debugPrint('📡 PIN: received action=$action');

        if (action == 'add') {
          try {
            final pin = SharedPinModel.fromJson(Map<String, dynamic>.from(data)
              ..remove('action'));
            onAdd(pin);
          } catch (e) {
            debugPrint('❌ PIN: parse error on add → $e');
          }
        } else if (action == 'remove') {
          final pinId = data['id'] as String?;
          if (pinId != null) onRemove(pinId);
        }
      },
    );

    channel.subscribe();
    return channel;
  }

  void unsubscribe(RealtimeChannel channel) {
    _client.removeChannel(channel);
  }
}
