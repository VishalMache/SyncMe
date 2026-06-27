// ignore_for_file: use_null_aware_elements
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../model/room_model.dart';
import '../model/room_member_model.dart';

class RoomRepository {
  final SupabaseClient _client = Supabase.instance.client;

  String get _uid {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw Exception('User not authenticated');
    return uid;
  }

  // ── 1. Create room ───────────────────────────────────────────────────────
  Future<RoomModel> createRoom({
    required String groupId,
    required String name,
    String? description,
    bool startImmediately = false,
  }) async {
    debugPrint('🔄 ROOM: creating "$name"...');

    final response = await _client.from('rooms').insert({
      'group_id': groupId,
      'created_by': _uid,
      'name': name,
      'description': description,
      'start_immediately': startImmediately,
      'status': startImmediately ? 'active' : 'pending',
      if (startImmediately) 'started_at': DateTime.now().toUtc().toIso8601String(),
    }).select().single();

    final room = RoomModel.fromJson(response);
    debugPrint('✅ ROOM: created → ${room.id}');

    // Auto-join creator
    await _client.from('room_members').insert({
      'room_id': room.id,
      'user_id': _uid,
    });

    // Generate room code
    await _generateRoomCode(room.id);

    return room;
  }

  // ── 2. Generate room code ────────────────────────────────────────────────
  Future<String> _generateRoomCode(String roomId) async {
    final response = await _client
        .rpc('generate_room_code', params: {'p_room_id': roomId});
    final data = Map<String, dynamic>.from(response as Map);
    return data['room_code'].toString();
  }

  // ── 3. Get room ──────────────────────────────────────────────────────────
  Future<RoomModel> getRoom(String roomId) async {
    final response = await _client
        .from('rooms')
        .select()
        .eq('id', roomId)
        .single();
    return RoomModel.fromJson(response);
  }

  // ── 4. Get rooms for group ───────────────────────────────────────────────
  Future<List<RoomModel>> getGroupRooms(String groupId) async {
    final response = await _client
        .from('rooms')
        .select()
        .eq('group_id', groupId)
        .order('created_at', ascending: false);

    return response.map<RoomModel>((r) => RoomModel.fromJson(r)).toList();
  }

  // ── 5. Get recent rooms for the current user ─────────────────────────────
  Future<List<RoomModel>> getMyRecentRooms({int limit = 5}) async {
    final response = await _client
        .from('room_members')
        .select('rooms(*)')
        .eq('user_id', _uid)
        .isFilter('left_at', null)
        .order('joined_at', ascending: false)
        .limit(limit);

    final rooms = <RoomModel>[];
    for (final row in response) {
      final roomData = row['rooms'] as Map<String, dynamic>?;
      if (roomData != null) {
        try {
          rooms.add(RoomModel.fromJson(roomData));
        } catch (_) {}
      }
    }
    return rooms;
  }

  DateTime? _lastJoinAttempt;
  static const Duration _joinCooldown = Duration(seconds: 3);

  // ── 5. Join room by code ─────────────────────────────────────────────────
  Future<RoomModel> joinRoomByCode(String roomCode) async {
    // Rate limiting check
    if (_lastJoinAttempt != null) {
      final timeSinceLastAttempt = DateTime.now().difference(_lastJoinAttempt!);
      if (timeSinceLastAttempt < _joinCooldown) {
        final remainingSeconds = (_joinCooldown - timeSinceLastAttempt).inSeconds;
        throw Exception('Please wait $remainingSeconds seconds before trying again');
      }
    }
    _lastJoinAttempt = DateTime.now();

    final response = await _client
        .from('rooms')
        .select()
        .eq('room_code', roomCode.toUpperCase().trim())
        .maybeSingle();

    if (response == null) {
      throw Exception('Invalid room code');
    }

    final room = RoomModel.fromJson(response);

    if (room.status == 'ended') {
      throw Exception('This room has already ended');
    }

    // Already a member?
    final existing = await _client
        .from('room_members')
        .select()
        .eq('room_id', room.id)
        .eq('user_id', _uid)
        .maybeSingle();

    if (existing != null) {
      debugPrint('✅ ROOM: already a member');
      return room;
    }

    await _client.from('room_members').insert({
      'room_id': room.id,
      'user_id': _uid,
    });

    debugPrint('✅ ROOM: joined ${room.name}');
    return room;
  }

  // ── 6. Get room members ──────────────────────────────────────────────────
  Future<List<RoomMemberModel>> getRoomMembers(String roomId) async {
    final response = await _client
        .from('room_members')
        .select('*, users(display_name, avatar_url)')
        .eq('room_id', roomId)
        .isFilter('left_at', null);

    final List<RoomMemberModel> members = [];
    for (final row in response) {
      // Try the FK join first
      final userData = row['users'] as Map<String, dynamic>? ?? {};
      String? displayName = userData['display_name'] as String?;
      String? avatarUrl = userData['avatar_url'] as String?;

      // Fallback: if join returned nothing, fetch profile directly
      if ((displayName == null || displayName.isEmpty) && row['user_id'] != null) {
        try {
          final profile = await _client
              .from('users')
              .select('display_name, avatar_url')
              .eq('id', row['user_id'] as String)
              .maybeSingle();
          if (profile != null) {
            displayName = profile['display_name'] as String?;
            avatarUrl = profile['avatar_url'] as String?;
          }
        } catch (e) {
          debugPrint('⚠️ ROOM: profile fallback failed for ${row['user_id']} → $e');
        }
      }

      try {
        members.add(RoomMemberModel.fromJson({
          ...row,
          'display_name': displayName,
          'avatar_url': avatarUrl,
        }));
      } catch (e) {
        debugPrint('⚠️ ROOM: member parse error → $e');
      }
    }
    return members;
  }

  // ── 7. Start room (creator only) ─────────────────────────────────────────
  Future<RoomModel> startRoom(String roomId) async {
    debugPrint('🔄 ROOM: starting $roomId...');
    await _client.rpc('transition_room_status', params: {
      'p_room_id': roomId,
      'p_new_status': 'active',
    });
    final room = await getRoom(roomId);
    debugPrint('✅ ROOM: started → ${room.status}');
    return room;
  }

  // ── 8. End room (creator only) ───────────────────────────────────────────
  Future<RoomModel> endRoom(String roomId) async {
    debugPrint('🔄 ROOM: ending $roomId...');
    await _client.rpc('transition_room_status', params: {
      'p_room_id': roomId,
      'p_new_status': 'ended',
    });
    final room = await getRoom(roomId);
    debugPrint('✅ ROOM: ended');
    return room;
  }

  // ── 9. Leave room ────────────────────────────────────────────────────────
  Future<void> leaveRoom(String roomId) async {
    await _client
        .from('room_members')
        .update({'left_at': DateTime.now().toUtc().toIso8601String()})
        .eq('room_id', roomId)
        .eq('user_id', _uid);
    debugPrint('✅ ROOM: left $roomId');
  }

  // ── 10. Subscribe to room changes ────────────────────────────────────────
  RealtimeChannel subscribeToRoom({
    required String roomId,
    required void Function(RoomModel) onRoomUpdate,
    required void Function(List<RoomMemberModel>) onMembersUpdate,
  }) {
    final channel = _client.channel('room:$roomId');

    // Listen to room status changes
    channel.onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'rooms',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'id',
        value: roomId,
      ),
      callback: (payload) {
        debugPrint('🔄 ROOM: status update → ${payload.newRecord}');
        try {
          final room = RoomModel.fromJson(payload.newRecord);
          onRoomUpdate(room);
        } catch (e) {
          debugPrint('❌ ROOM: parse error → $e');
        }
      },
    );

    // Listen to member joins (INSERT)
    channel.onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'room_members',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'room_id',
        value: roomId,
      ),
      callback: (payload) async {
        debugPrint('🔄 ROOM: member joined');
        final members = await getRoomMembers(roomId);
        onMembersUpdate(members);
      },
    );

    // Listen to member updates (e.g., left_at set when member leaves)
    channel.onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'room_members',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'room_id',
        value: roomId,
      ),
      callback: (payload) async {
        debugPrint('🔄 ROOM: member updated');
        final members = await getRoomMembers(roomId);
        onMembersUpdate(members);
      },
    );

    channel.subscribe();
    return channel;
  }

  void unsubscribe(RealtimeChannel channel) {
    _client.removeChannel(channel);
  }

  // ── 11. Delete room (creator only) ───────────────────────────────────────
  Future<void> deleteRoom(String roomId) async {
    debugPrint('🔄 ROOM: deleting $roomId...');
    // This will delete room, members, route_logs, etc. if ON DELETE CASCADE is set
    await _client.from('rooms').delete().eq('id', roomId);
    debugPrint('✅ ROOM: deleted');
  }
}