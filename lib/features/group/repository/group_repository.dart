// ignore_for_file: use_null_aware_elements
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../model/group_model.dart';
import '../model/member_model.dart';

class GroupRepository {
  final SupabaseClient _client = Supabase.instance.client;

  String get _uid {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw Exception('User not authenticated');
    return uid;
  }

  Future<GroupModel> createGroup({
    required String name,
    String? description,
    String? avatarUrl,
  }) async {
    debugPrint('🔄 GROUP: creating group "$name"...');
    final response = await _client.from('groups').insert({
      'name': name,
      'description': description,
      'avatar_url': avatarUrl,
      'owner_id': _uid,
      'max_members': 50,
    }).select().single();
    final group = GroupModel.fromJson(response);
    debugPrint('✅ GROUP: created → ${group.id}');
    debugPrint('✅ GROUP: created → ${group.name}');
    await _client.from('group_members').insert({
      'group_id': group.id,
      'user_id': _uid,
      'role': 'owner',
    });
    return group;
  }

  Future<List<GroupModel>> getMyGroups() async {
    final response = await _client
        .from('group_members')
        .select('group_id, groups(*)')
        .eq('user_id', _uid);
    final groups = <GroupModel>[];
    for (final row in response) {
      final groupData = row['groups'];
      if (groupData != null) {
        groups.add(GroupModel.fromJson(groupData as Map<String, dynamic>));
      }
    }
    debugPrint('✅ GROUP: fetched ${groups.length} groups');
    return groups;
  }

  Future<GroupModel> getGroup(String groupId) async {
    final response = await _client
        .from('groups')
        .select()
        .eq('id', groupId)
        .single();
    return GroupModel.fromJson(response);
  }

  Future<GroupModel> updateGroup({
    required String groupId,
    String? name,
    String? description,
    String? avatarUrl,
  }) async {
    final updates = <String, dynamic>{
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
    };
    final response = await _client
        .from('groups')
        .update(updates)
        .eq('id', groupId)
        .select()
        .single();
    return GroupModel.fromJson(response);
  }

  Future<String> uploadGroupAvatar({
    required String groupId,
    required File file,
  }) async {
    final path = '$groupId/avatar.jpg';
    await _client.storage.from('group-avatars').upload(
          path,
          file,
          fileOptions: const FileOptions(
            upsert: true,
            contentType: 'image/jpeg',
          ),
        );
    final publicUrl =
        _client.storage.from('group-avatars').getPublicUrl(path);
    await updateGroup(groupId: groupId, avatarUrl: publicUrl);
    return publicUrl;
  }

  Future<List<MemberModel>> getGroupMembers(String groupId) async {
    try {
      final response = await _client
          .from('group_members')
          .select('*, users!inner(display_name, avatar_url, phone)')
          .eq('group_id', groupId);

      debugPrint('✅ GROUP: fetched ${response.length} members for $groupId');

      final List<MemberModel> members = [];
      for (final row in response) {
        final dynamic userDataRaw = row['users'];
        Map<String, dynamic> userData = {};

        if (userDataRaw is Map) {
          userData = Map<String, dynamic>.from(userDataRaw);
        } else if (userDataRaw is List && userDataRaw.isNotEmpty) {
          userData = Map<String, dynamic>.from(userDataRaw.first as Map);
        }

        // Merge user details into the member model
        String? displayName = userData['display_name'] as String?;
        String? avatarUrl = userData['avatar_url'] as String?;
        String? phone = userData['phone'] as String?;

        if ((displayName == null || displayName.isEmpty) && row['user_id'] != null) {
          try {
            final profile = await _client
                .from('users')
                .select('display_name, avatar_url, phone')
                .eq('id', row['user_id'] as String)
                .maybeSingle();
            if (profile != null) {
              displayName = profile['display_name'] as String?;
              avatarUrl = profile['avatar_url'] as String?;
              phone = profile['phone'] as String?;
            }
          } catch (e) {
            debugPrint('⚠️ GROUP: profile fallback failed for ${row['user_id']} → $e');
          }
        }

        members.add(MemberModel.fromJson({
          ...row,
          'display_name': (displayName == null || displayName.isEmpty) ? 'SyncUp User' : displayName,
          'avatar_url': avatarUrl,
          'phone': phone,
        }));
      }
      return members;
    } catch (e) {
      debugPrint('❌ GROUP: getGroupMembers failed → $e');
      rethrow;
    }
  }

  Future<void> removeMember({
    required String groupId,
    required String userId,
  }) async {
    await _client
        .from('group_members')
        .delete()
        .eq('group_id', groupId)
        .eq('user_id', userId);
    debugPrint('✅ GROUP: removed member $userId from $groupId');
  }

  Future<Map<String, String>> generateInvite(String groupId) async {
    debugPrint('🧪 INVITE: using RPC path — groupId=$groupId');
    final response = await _client
        .rpc('generate_group_invite', params: {'p_group_id': groupId});
    debugPrint('🧪 INVITE: raw response = $response (${response?.runtimeType})');
    if (response == null) {
      throw Exception('Failed to generate invite');
    }
    final Map<String, dynamic> data;
    if (response is Map) {
      data = Map<String, dynamic>.from(response);
    } else {
      throw Exception('Unexpected format: ${response.runtimeType}');
    }
    final inviteCode = data['invite_code'];
    final inviteLink = data['invite_link'];
    if (inviteCode == null || inviteLink == null) {
      throw Exception('Invite generation returned incomplete data');
    }
    debugPrint('✅ GROUP: invite generated → $inviteCode');
    return {
      'invite_code': inviteCode.toString(),
      'invite_link': inviteLink.toString(),
    };
  }

  Future<Map<String, dynamic>> rotateInviteCode(String groupId) async {
    final response = await _client
        .rpc('generate_group_invite', params: {'p_group_id': groupId});
    
    if (response == null) {
      throw Exception('Failed to rotate invite code');
    }
    
    return response as Map<String, dynamic>;
  }

  DateTime? _lastJoinAttempt;
  static const Duration _joinCooldown = Duration(seconds: 3);

  Future<GroupModel> joinGroupByCode(String inviteCode) async {
    // Rate limiting check
    if (_lastJoinAttempt != null) {
      final timeSinceLastAttempt = DateTime.now().difference(_lastJoinAttempt!);
      if (timeSinceLastAttempt < _joinCooldown) {
        final remainingSeconds = (_joinCooldown - timeSinceLastAttempt).inSeconds;
        throw Exception('Please wait $remainingSeconds seconds before trying again');
      }
    }
    _lastJoinAttempt = DateTime.now();

    debugPrint('🔄 GROUP: joining with code "${inviteCode.toUpperCase().trim()}"');
    final groupResponse = await _client
        .from('groups')
        .select()
        .eq('invite_code', inviteCode.toUpperCase().trim())
        .maybeSingle();
    debugPrint('🔄 GROUP: query result → $groupResponse');
    if (groupResponse == null) {
      throw Exception('Invalid or expired invite code');
    }
    final group = GroupModel.fromJson(groupResponse);
    final existing = await _client
        .from('group_members')
        .select()
        .eq('group_id', group.id)
        .eq('user_id', _uid)
        .maybeSingle();
    if (existing != null) {
      debugPrint('✅ GROUP: already a member of ${group.name}');
      return group;
    }
    final members = await _client
        .from('group_members')
        .select()
        .eq('group_id', group.id);
    if (members.length >= group.maxMembers) {
      throw Exception('Group is full (${group.maxMembers} members max)');
    }
    await _client.from('group_members').insert({
      'group_id': group.id,
      'user_id': _uid,
      'role': 'member',
    });
    debugPrint('✅ GROUP: joined ${group.name}');
    return group;
  }

  Future<void> deleteGroup(String groupId) async {
    debugPrint('🔄 GROUP: deleting group "$groupId"...');
    await _client.from('groups').delete().eq('id', groupId);
    debugPrint('✅ GROUP: deleted "$groupId"');
  }
}
