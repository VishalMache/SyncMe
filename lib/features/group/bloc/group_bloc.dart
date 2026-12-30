import 'dart:async';
import 'dart:io';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/utils/api_errors.dart';
import '../model/group_model.dart';
import '../model/member_model.dart';
import '../repository/group_repository.dart';

// ── Events ───────────────────────────────────────────────────────────────────

abstract class GroupEvent extends Equatable {
  const GroupEvent();
  @override
  List<Object?> get props => [];
}

class GroupsLoadRequested extends GroupEvent {
  const GroupsLoadRequested();
}

class GroupLoadRequested extends GroupEvent {
  final String groupId;
  const GroupLoadRequested(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

class GroupCreateRequested extends GroupEvent {
  final String name;
  final String? description;
  final File? avatarFile;
  const GroupCreateRequested({
    required this.name,
    this.description,
    this.avatarFile,
  });
  @override
  List<Object?> get props => [name, description];
}

class GroupUpdateRequested extends GroupEvent {
  final String groupId;
  final String? name;
  final String? description;
  const GroupUpdateRequested({
    required this.groupId,
    this.name,
    this.description,
  });
  @override
  List<Object?> get props => [groupId, name, description];
}

class GroupMembersLoadRequested extends GroupEvent {
  final String groupId;
  const GroupMembersLoadRequested(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

class GroupMemberRemoveRequested extends GroupEvent {
  final String groupId;
  final String userId;
  const GroupMemberRemoveRequested({
    required this.groupId,
    required this.userId,
  });
  @override
  List<Object?> get props => [groupId, userId];
}

class GroupInviteRequested extends GroupEvent {
  final String groupId;
  const GroupInviteRequested(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

class GroupInviteRotateRequested extends GroupEvent {
  final String groupId;
  const GroupInviteRotateRequested(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

class GroupJoinByCodeRequested extends GroupEvent {
  final String inviteCode;
  const GroupJoinByCodeRequested(this.inviteCode);
  @override
  List<Object?> get props => [inviteCode];
}

class GroupDeleteRequested extends GroupEvent {
  final String groupId;
  const GroupDeleteRequested(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

// ── States ───────────────────────────────────────────────────────────────────

abstract class GroupState extends Equatable {
  const GroupState();
  @override
  List<Object?> get props => [];
}

class GroupInitial extends GroupState {
  const GroupInitial();
}

class GroupLoading extends GroupState {
  const GroupLoading();
}

class GroupsLoaded extends GroupState {
  final List<GroupModel> groups;
  const GroupsLoaded(this.groups);
  @override
  List<Object?> get props => [groups];
}

class GroupLoaded extends GroupState {
  final GroupModel group;
  final List<MemberModel> members;
  const GroupLoaded({required this.group, this.members = const []});
  @override
  List<Object?> get props => [group, members];
}

class GroupCreated extends GroupState {
  final GroupModel group;
  const GroupCreated(this.group);
  @override
  List<Object?> get props => [group];
}

class GroupJoined extends GroupState {
  final GroupModel group;
  const GroupJoined(this.group);
  @override
  List<Object?> get props => [group];
}

/// The user left the group.
class GroupLeft extends GroupState {
  final String groupId;
  const GroupLeft(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

class GroupDeleted extends GroupState {
  final String groupId;
  const GroupDeleted(this.groupId);
  @override
  List<Object?> get props => [groupId];
}

class GroupInviteReady extends GroupState {
  final String groupId;
  final String inviteCode;
  const GroupInviteReady({required this.groupId, required this.inviteCode});
  @override
  List<Object?> get props => [groupId, inviteCode];
}

class GroupError extends GroupState {
  final String message;
  const GroupError(this.message);
  @override
  List<Object?> get props => [message];
}

// ── Bloc ─────────────────────────────────────────────────────────────────────

class GroupBloc extends Bloc<GroupEvent, GroupState> {
  final GroupRepository _groupRepository;

  GroupBloc({required GroupRepository groupRepository})
      : _groupRepository = groupRepository,
        super(const GroupInitial()) {
    on<GroupsLoadRequested>(_onGroupsLoadRequested);
    on<GroupLoadRequested>(_onGroupLoadRequested);
    on<GroupCreateRequested>(_onGroupCreateRequested);
    on<GroupUpdateRequested>(_onGroupUpdateRequested);
    on<GroupMembersLoadRequested>(_onGroupMembersLoadRequested);
    on<GroupMemberRemoveRequested>(_onGroupMemberRemoveRequested);
    on<GroupInviteRequested>(_onGroupInviteRequested);
    on<GroupInviteRotateRequested>(_onGroupInviteRotateRequested);
    on<GroupJoinByCodeRequested>(_onGroupJoinByCodeRequested);
    on<GroupDeleteRequested>(_onGroupDeleteRequested);
  }

  // ── Handlers ─────────────────────────────────────────────────────────────

  Future<void> _onGroupsLoadRequested(
    GroupsLoadRequested event,
    Emitter<GroupState> emit,
  ) async {
    emit(const GroupLoading());
    try {
      final groups = await _groupRepository.getMyGroups();
      emit(GroupsLoaded(groups));
    } catch (e) {
      debugPrint('❌ GROUP: load groups failed → $e');
      emit(GroupError(errorText(e)));
    }
  }

  Future<void> _onGroupLoadRequested(
    GroupLoadRequested event,
    Emitter<GroupState> emit,
  ) async {
    emit(const GroupLoading());
    try {
      final group = await _groupRepository.getGroup(event.groupId);
      final members =
          await _groupRepository.getGroupMembers(event.groupId);
      emit(GroupLoaded(group: group, members: members));
    } catch (e) {
      debugPrint('❌ GROUP: load group failed → $e');
      emit(GroupError(errorText(e)));
    }
  }

  Future<void> _onGroupCreateRequested(
    GroupCreateRequested event,
    Emitter<GroupState> emit,
  ) async {
    emit(const GroupLoading());
    try {
      final group = await _groupRepository.createGroup(
        name: event.name,
        description: event.description,
      );

      // Upload avatar if provided
      if (event.avatarFile != null) {
        try {
          await _groupRepository.uploadGroupAvatar(
            groupId: group.id,
            file: event.avatarFile!,
          );
        } catch (e) {
          // The group exists. A retry of the form would create a second one.
          debugPrint('Group photo was not uploaded: $e');
        }
      }

      debugPrint('✅ GROUP: created → ${group.name}');
      emit(GroupCreated(group));
    } catch (e) {
      debugPrint('❌ GROUP: create failed → $e');
      emit(GroupError(errorText(e)));
    }
  }

  Future<void> _onGroupUpdateRequested(
    GroupUpdateRequested event,
    Emitter<GroupState> emit,
  ) async {
    try {
      final updated = await _groupRepository.updateGroup(
        groupId: event.groupId,
        name: event.name,
        description: event.description,
      );
      final members =
          await _groupRepository.getGroupMembers(event.groupId);
      emit(GroupLoaded(group: updated, members: members));
    } catch (e) {
      emit(GroupError(errorText(e)));
    }
  }

  Future<void> _onGroupMembersLoadRequested(
    GroupMembersLoadRequested event,
    Emitter<GroupState> emit,
  ) async {
    try {
      final members =
          await _groupRepository.getGroupMembers(event.groupId);
      if (state is GroupLoaded) {
        final current = state as GroupLoaded;
        emit(GroupLoaded(group: current.group, members: members));
      }
    } catch (e) {
      emit(GroupError(errorText(e)));
    }
  }

  Future<void> _onGroupMemberRemoveRequested(
    GroupMemberRemoveRequested event,
    Emitter<GroupState> emit,
  ) async {
    try {
      await _groupRepository.removeMember(
        groupId: event.groupId,
        userId: event.userId,
      );
      if (event.userId == _groupRepository.currentUserId) {
        emit(GroupLeft(event.groupId));
      } else {
        add(GroupMembersLoadRequested(event.groupId));
      }
    } catch (e) {
      emit(GroupError(errorText(e)));
    }
  }

  Future<void> _onGroupInviteRequested(
          GroupInviteRequested event, Emitter<GroupState> emit) =>
      _showInvite(event.groupId, false, emit);

  Future<void> _onGroupInviteRotateRequested(
          GroupInviteRotateRequested event, Emitter<GroupState> emit) =>
      _showInvite(event.groupId, true, emit);

  Future<void> _showInvite(
      String groupId, bool renew, Emitter<GroupState> emit) async {
    final before = state;
    emit(const GroupLoading());
    try {
      final code = await _groupRepository.getInvite(groupId, renew: renew);
      emit(GroupInviteReady(groupId: groupId, inviteCode: code));
    } catch (e) {
      debugPrint('Invite did not load: $e');
      emit(GroupError(errorText(e)));
      if (before is GroupInviteReady) emit(before);
    }
  }

  Future<void> _onGroupJoinByCodeRequested(
    GroupJoinByCodeRequested event,
    Emitter<GroupState> emit,
  ) async {
    emit(const GroupLoading());
    try {
      final group =
          await _groupRepository.joinGroupByCode(event.inviteCode);
      emit(GroupJoined(group));
    } catch (e) {
      debugPrint('❌ GROUP: join failed → $e');
      emit(GroupError(errorText(e)));
    }
  }

  Future<void> _onGroupDeleteRequested(
    GroupDeleteRequested event,
    Emitter<GroupState> emit,
  ) async {
    emit(const GroupLoading());
    try {
      await _groupRepository.deleteGroup(event.groupId);
      emit(GroupDeleted(event.groupId));
    } catch (e) {
      debugPrint('❌ GROUP: delete failed → $e');
      emit(GroupError(errorText(e)));
    }
  }
}