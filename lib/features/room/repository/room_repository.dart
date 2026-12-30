import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/utils/api_errors.dart';
import '../model/room_member_model.dart';
import '../model/room_model.dart';

class RoomRepository {
  final SupabaseClient _client = Supabase.instance.client;

  RoomModel _room(Map<String, dynamic> reply) =>
      RoomModel.fromJson(reply['room'] as Map<String, dynamic>);

  Future<RoomModel> createRoom({
    required String groupId,
    required String name,
    String? description,
    bool startImmediately = false,
  }) async =>
      _room(await _client.call('create_room', {
        'p_group_id': groupId,
        'p_name': name,
        'p_description': description,
        'p_start': startImmediately,
      }));

  Future<RoomModel> getRoom(String roomId) async {
    final row =
        await _client.from('rooms').select().eq('id', roomId).maybeSingle();
    if (row == null) throw const RuleException('not_found');
    return RoomModel.fromJson(row);
  }

  /// Secret that lets members recognise each other without internet.
  Future<String?> getMeshKey(String roomId) async {
    final row = await _client
        .from('rooms')
        .select('mesh_key')
        .eq('id', roomId)
        .maybeSingle();
    return row?['mesh_key'] as String?;
  }

  Future<List<RoomModel>> getGroupRooms(String groupId) async {
    final rows = await _client
        .from('rooms')
        .select()
        .eq('group_id', groupId)
        .order('created_at', ascending: false);
    return rows.map(RoomModel.fromJson).toList();
  }

  Future<List<RoomModel>> getMyRecentRooms({int limit = 20}) async {
    final rows = await _client
        .from('room_members')
        .select('rooms(*)')
        .eq('user_id', _client.auth.currentUser!.id)
        .isFilter('left_at', null)
        .order('joined_at', ascending: false)
        .limit(limit);
    return [
      for (final row in rows)
        if (row['rooms'] != null)
          RoomModel.fromJson(row['rooms'] as Map<String, dynamic>),
    ];
  }

  Future<RoomModel> joinRoomByCode(String code) async =>
      _room(await _client.call('join_room', {'p_code': code.trim()}));

  /// For members of the group. Also used to come back after leaving.
  Future<RoomModel> joinRoom(String roomId) async =>
      _room(await _client.call('join_room', {'p_room_id': roomId}));

  /// Everyone who is or was in the room.
  Future<List<RoomMemberModel>> getAllMembers(String roomId) async {
    final rows = await _client
        .rpc('get_room_members', params: {'p_room_id': roomId}) as List;
    return rows
        .cast<Map<String, dynamic>>()
        .map(RoomMemberModel.fromJson)
        .toList();
  }

  /// Everyone who is in the room now.
  Future<List<RoomMemberModel>> getRoomMembers(String roomId) async =>
      (await getAllMembers(roomId)).where((m) => m.leftAt == null).toList();

  /// Last known positions, in the shape of a `location_update` message.
  Future<List<Map<String, dynamic>>> getPositions(String roomId) async {
    final rows = await _client
        .from('member_positions')
        .select()
        .eq('room_id', roomId);
    return [
      for (final r in rows)
        {
          'user_id': r['user_id'],
          'latitude': r['lat'],
          'longitude': r['lng'],
          'accuracy': r['accuracy'],
          'battery_pct': r['battery_pct'],
          'is_paused': r['is_paused'],
          'is_sos': r['is_sos'],
          'timestamp': r['updated_at'],
        },
    ];
  }

  Future<RoomModel> _setStatus(String roomId, String status) async =>
      _room(await _client.call(
          'set_room_status', {'p_room_id': roomId, 'p_status': status}));

  Future<RoomModel> startRoom(String roomId) =>
      _setStatus(roomId, RoomStatus.active);

  Future<RoomModel> endRoom(String roomId) =>
      _setStatus(roomId, RoomStatus.ended);

  Future<void> leaveRoom(String roomId) =>
      _client.call('leave_room', {'p_room_id': roomId});

  Future<void> deleteRoom(String roomId) =>
      _client.call('delete_room', {'p_room_id': roomId});
}
