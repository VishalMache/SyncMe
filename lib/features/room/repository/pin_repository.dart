import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../core/utils/api_errors.dart';
import '../model/shared_pin_model.dart';

/// Changes reach the other members through `RoomChannelService`.
class PinRepository {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<SharedPinModel>> getPins(String roomId) async {
    final rows = await _client
        .from('shared_pins')
        .select()
        .eq('room_id', roomId)
        .eq('is_active', true)
        .order('created_at', ascending: true);
    return rows.map(SharedPinModel.fromJson).toList();
  }

  Future<SharedPinModel> dropPin({
    required String roomId,
    required String type,
    required String label,
    String? note,
    required double latitude,
    required double longitude,
  }) async {
    final reply = await _client.call('drop_pin', {
      'p_id': const Uuid().v4(),
      'p_room_id': roomId,
      'p_type': type,
      'p_label': label,
      'p_note': note,
      'p_lat': latitude,
      'p_lng': longitude,
    });
    return SharedPinModel.fromJson(reply['pin'] as Map<String, dynamic>);
  }

  Future<void> removePin(String pinId) =>
      _client.call('remove_pin', {'p_pin_id': pinId});
}
