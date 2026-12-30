import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/utils/api_errors.dart';
import '../model/group_model.dart';
import '../model/member_model.dart';

class GroupRepository {
  final SupabaseClient _client = Supabase.instance.client;

  String? get currentUserId => _client.auth.currentUser?.id;

  GroupModel _group(Map<String, dynamic> reply) =>
      GroupModel.fromJson(reply['group'] as Map<String, dynamic>);

  Future<GroupModel> createGroup(
          {required String name, String? description}) async =>
      _group(await _client.call(
          'create_group', {'p_name': name, 'p_description': description}));

  Future<List<GroupModel>> getMyGroups() async {
    // The server returns only groups the user belongs to.
    final rows = await _client.from('groups').select().order('created_at');
    return rows.map(GroupModel.fromJson).toList();
  }

  Future<GroupModel> getGroup(String groupId) async {
    final row =
        await _client.from('groups').select().eq('id', groupId).maybeSingle();
    if (row == null) throw const RuleException('not_found');
    return GroupModel.fromJson(row);
  }

  Future<GroupModel> updateGroup({
    required String groupId,
    String? name,
    String? description,
    String? avatarUrl,
  }) async {
    final row = await _client
        .from('groups')
        .update({
          'updated_at': DateTime.now().toUtc().toIso8601String(),
          'name': ?name,
          'description': ?description,
          'avatar_url': ?avatarUrl,
        })
        .eq('id', groupId)
        .select()
        .maybeSingle();
    if (row == null) throw const RuleException('not_owner');
    return GroupModel.fromJson(row);
  }

  Future<void> uploadGroupAvatar(
      {required String groupId, required File file}) async {
    final path = '$groupId/avatar.jpg';
    final bucket = _client.storage.from('group-avatars');
    await bucket.upload(path, file,
        fileOptions:
            const FileOptions(upsert: true, contentType: 'image/jpeg'));
    final version = DateTime.now().millisecondsSinceEpoch;
    await updateGroup(
        groupId: groupId, avatarUrl: '${bucket.getPublicUrl(path)}?v=$version');
  }

  Future<List<MemberModel>> getGroupMembers(String groupId) async {
    final rows = await _client
        .rpc('get_group_members', params: {'p_group_id': groupId}) as List;
    return rows
        .cast<Map<String, dynamic>>()
        .map(MemberModel.fromJson)
        .toList();
  }

  /// Removes a member, or leaves the group when [userId] is the user's own id.
  Future<void> removeMember(
          {required String groupId, required String userId}) =>
      _client.call('remove_group_member',
          {'p_group_id': groupId, 'p_user_id': userId});

  /// The invite code. [renew] replaces it, which makes the old one useless.
  Future<String> getInvite(String groupId, {bool renew = false}) async {
    final reply = await _client
        .call('group_invite', {'p_group_id': groupId, 'p_rotate': renew});
    return reply['invite_code'] as String;
  }

  Future<GroupModel> joinGroupByCode(String code) async =>
      _group(await _client.call('join_group', {'p_code': code.trim()}));

  Future<void> deleteGroup(String groupId) =>
      _client.call('delete_group', {'p_group_id': groupId});
}
