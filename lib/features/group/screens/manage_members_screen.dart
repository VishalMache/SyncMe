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
        // The invite page uses the same bloc, so load the members again after.
        onPressed: () async {
          await context.push('/group/${widget.groupId}/invite');
          if (mounted) _reload();
        },
        style: LakeButtons.dark,
        icon: const Icon(LucideIcons.userPlus, size: 20),
        label: const Text('Invite people'),
      ),
      body: BlocBuilder<GroupBloc, GroupState>(
        builder: (context, state) {
          if (state is! GroupLoaded && state is! GroupError) {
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

          if (state is! GroupLoaded) return const SizedBox.shrink(); // Not reached.

          final group = state.group;
          final isOwner = group.ownerId == _currentUid;

          // The owner comes first, then everybody else.
          final members = [
            for (final owner in [true, false])
              ...state.members.where((m) =>
                  (m.userId == group.ownerId) == owner &&
                  (m.displayName ?? '')
                      .toLowerCase()
                      .contains(_searchQuery.toLowerCase())),
          ];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  style: AppTextStyles.bodyLarge,
                  decoration: InputDecoration(
                    hintText: 'Search ${state.members.length} '
                        '${state.members.length == 1 ? 'member' : 'members'}',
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
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: members.isEmpty ? 1 : members.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, i) {
                      if (members.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            _searchQuery.isEmpty
                                ? 'Nobody here yet. Invite people to join this group.'
                                : 'Nobody matches "$_searchQuery".',
                            style: AppTextStyles.bodyLarge
                                .copyWith(color: AppColors.onSurfaceMuted),
                          ),
                        );
                      }
                      final m = members[i];
                      return _MemberTile(
                        member: m,
                        isOwner: isOwner,
                        isCurrentUser: m.userId == _currentUid,
                        groupOwnerId: group.ownerId,
                        onRemove: () => _confirmRemove(context, m),
                      );
                    },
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
    final confirmed = await lakeConfirm(
      context,
      title: 'Remove member',
      text: 'Remove ${member.displayName ?? "this member"} from the group?',
      yes: 'Remove',
      danger: true,
    );

    if (confirmed && context.mounted) {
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

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 68),
      child: Row(
        children: [
          LakeAvatar(
              url: member.avatarUrl, id: member.userId, name: name, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Text.rich(
              TextSpan(text: name, children: [
                if (isCurrentUser)
                  const TextSpan(
                      text: ' · You',
                      style: TextStyle(
                          color: AppColors.onSurfaceMuted,
                          fontWeight: FontWeight.w500)),
              ]),
              style: AppTextStyles.headlineSmall.copyWith(fontSize: 16),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          if (isGroupOwner) const LakePill.muted('Owner'),
          // Only the owner can remove other people.
          if (isOwner && !isCurrentUser && !isGroupOwner)
            TextButton(
              onPressed: onRemove,
              style: TextButton.styleFrom(
                  foregroundColor: AppColors.error,
                  padding: const EdgeInsets.only(left: 12),
                  alignment: Alignment.centerRight,
                  minimumSize: const Size(48, 48)),
              child: const Text('Remove'),
            ),
        ],
      ),
    );
  }
}
