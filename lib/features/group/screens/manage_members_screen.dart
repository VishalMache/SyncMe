// lib/features/group/screens/manage_members_screen.dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../bloc/group_bloc.dart';
import '../model/member_model.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';

class ManageMembersScreen extends StatefulWidget {
  final String groupId;
  const ManageMembersScreen({super.key, required this.groupId});

  @override
  State<ManageMembersScreen> createState() => _ManageMembersScreenState();
}

class _ManageMembersScreenState extends State<ManageMembersScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  String get _currentUid => Supabase.instance.client.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    context.read<GroupBloc>().add(GroupLoadRequested(widget.groupId));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _reload() =>
      context.read<GroupBloc>().add(GroupLoadRequested(widget.groupId));

  @override
  Widget build(BuildContext context) {
    return LakePage(
      title: 'Members',
      bottom: ElevatedButton.icon(
        onPressed: () => context.push('/group/${widget.groupId}/invite'),
        icon: const Icon(LucideIcons.userPlus, size: 20),
        label: const Text('Invite More Members'),
      ),
      body: BlocBuilder<GroupBloc, GroupState>(
        builder: (context, state) {
          if (state is GroupLoading || state is GroupInitial) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }

          if (state is GroupError) {
            return LakeState(
              icon: LucideIcons.cloudOff,
              title: state.message,
              action: 'Retry',
              onAction: _reload,
            );
          }

          if (state is! GroupLoaded) return const SizedBox.shrink();

          final group = state.group;
          final isOwner = group.ownerId == _currentUid;

          final members = state.members.where((m) {
            if (_searchQuery.isEmpty) return true;
            return (m.displayName ?? '').toLowerCase().contains(_searchQuery.toLowerCase());
          }).toList();

          final groupAdmins = members.where((m) => m.userId == group.ownerId).toList();
          final participants = members.where((m) => m.userId != group.ownerId).toList();

          Widget tile(MemberModel m) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _MemberTile(
                  member: m,
                  isOwner: isOwner,
                  isCurrentUser: m.userId == _currentUid,
                  groupOwnerId: group.ownerId,
                  onRemove: () => _confirmRemove(context, m),
                ),
              );

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  style: AppTextStyles.bodyLarge,
                  decoration: InputDecoration(
                    hintText: 'Search group members...',
                    hintStyle: AppTextStyles.bodyLarge
                        .copyWith(color: AppColors.onSurfaceMuted),
                    prefixIcon: const Icon(LucideIcons.search,
                        color: AppColors.onSurfaceMuted, size: 20),
                  ),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async => _reload(),
                  child: members.isEmpty
                      ? LakeState(
                          icon: _searchQuery.isEmpty
                              ? LucideIcons.users
                              : LucideIcons.searchX,
                          title: _searchQuery.isEmpty ? 'No Members' : 'No Results',
                          text: _searchQuery.isEmpty
                              ? 'Invite members to join this group.'
                              : 'No members match "$_searchQuery".',
                        )
                      : ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                          children: [
                            if (groupAdmins.isNotEmpty) ...[
                              const LakeLabel('Owner'),
                              ...groupAdmins.map(tile),
                              const SizedBox(height: 16),
                            ],
                            if (participants.isNotEmpty) ...[
                              LakeLabel('Participants (${participants.length})'),
                              ...participants.map(tile),
                            ],
                          ],
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmRemove(BuildContext context, MemberModel member) async {
    final confirmed = await showLakeSheet<bool>(
      context,
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Remove Member', style: AppTextStyles.displayMedium),
          const SizedBox(height: 8),
          Text(
            'Remove ${member.displayName ?? "this member"} from the group?',
            style: AppTextStyles.bodyLarge
                .copyWith(color: AppColors.onSurfaceMuted),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            style: LakeButtons.danger,
            onPressed: () => Navigator.pop(sheet, true),
            child: const Text('Remove'),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.pop(sheet, false),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.onSurface,
                minimumSize: const Size.fromHeight(48)),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<GroupBloc>().add(GroupMemberRemoveRequested(groupId: widget.groupId, userId: member.userId));
    }
  }
}

class _MemberTile extends StatelessWidget {
  final MemberModel member;
  final bool isOwner;
  final bool isCurrentUser;
  final String groupOwnerId;
  final VoidCallback onRemove;

  const _MemberTile({required this.member, required this.isOwner, required this.isCurrentUser, required this.groupOwnerId, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final isGroupOwner = member.userId == groupOwnerId;
    final name = (member.displayName == null ||
            member.displayName!.isEmpty ||
            member.displayName == 'Unknown')
        ? 'SyncMe User'
        : member.displayName!;

    return LakeRow(
      leading: LakeAvatar(url: member.avatarUrl, id: member.userId, size: 48),
      title: isCurrentUser ? '$name · You' : name,
      subtitle: isGroupOwner ? 'Owner' : 'Member',
      // Only the owner can remove other people.
      trailing: isOwner && !isCurrentUser && !isGroupOwner
          ? IconButton(
              onPressed: onRemove,
              tooltip: 'Remove',
              icon: const Icon(LucideIcons.circleMinus,
                  color: AppColors.error, size: 22),
            )
          : null,
    );
  }
}
