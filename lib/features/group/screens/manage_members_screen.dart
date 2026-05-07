import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../bloc/group_bloc.dart';
import '../model/member_model.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_radii.dart';
import '../../../core/widgets/app_inputs.dart';
import '../../../core/widgets/app_cards.dart';
import '../../../core/widgets/app_badges.dart';

class ManageMembersScreen extends StatefulWidget {
  final String groupId;
  const ManageMembersScreen({super.key, required this.groupId});

  @override
  State<ManageMembersScreen> createState() => _ManageMembersScreenState();
}

class _ManageMembersScreenState extends State<ManageMembersScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  String get _currentUid =>
      Supabase.instance.client.auth.currentUser?.id ?? '';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F9FA),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Manage Group Members', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_rounded, color: AppColors.primary),
            onPressed: () {},
          )
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: ElevatedButton.icon(
            onPressed: () {
              // Action to invite members
            },
            icon: const Icon(Icons.person_add_rounded, color: Colors.white),
            label: const Text('Invite More Members', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 8,
              shadowColor: AppColors.primary.withOpacity(0.5),
            ),
          ),
        ),
      ),
      body: BlocBuilder<GroupBloc, GroupState>(
        builder: (context, state) {
          if (state is GroupLoading || state is GroupInitial) {
            return ShimmerLoading.list();
          }

          if (state is GroupError) {
            return ErrorStateWidget(
              message: state.message,
              onRetry: () => context.read<GroupBloc>().add(GroupLoadRequested(widget.groupId)),
            );
          }

          if (state is! GroupLoaded) return const SizedBox.shrink();

          final group = state.group;
          final isOwner = group.ownerId == _currentUid;

          // Filter by search
          final members = state.members.where((m) {
            if (_searchQuery.isEmpty) return true;
            return (m.displayName ?? '')
                .toLowerCase()
                .contains(_searchQuery.toLowerCase());
          }).toList();

          final groupAdmins = members.where((m) => m.userId == group.ownerId).toList();
          final participants = members.where((m) => m.userId != group.ownerId).toList();

          return Column(
            children: [
              // Search bar
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F4F7),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: const InputDecoration(
                    hintText: 'Search members...',
                    hintStyle: TextStyle(color: Color(0xFF95A5A6)),
                    prefixIcon: Icon(Icons.search_rounded, color: Color(0xFF95A5A6)),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Members container
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF4FAF8),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  child: RefreshIndicator(
                    onRefresh: () async {
                      context.read<GroupBloc>().add(GroupLoadRequested(widget.groupId));
                    },
                    child: members.isEmpty
                        ? EmptyStateWidget(
                            icon: Icons.search_off_rounded,
                            title: _searchQuery.isEmpty ? 'No members' : 'No results',
                            subtitle: _searchQuery.isEmpty
                                ? 'Invite members to join this group.'
                                : 'No members match "$_searchQuery".',
                          )
                        : SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (groupAdmins.isNotEmpty) ...[
                                  const Text('GROUP ADMINS', style: TextStyle(color: Color(0xFF607D8B), fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1.2)),
                                  const SizedBox(height: 16),
                                  ...groupAdmins.map((m) => _MemberTile(
                                        member: m,
                                        isOwner: isOwner,
                                        isCurrentUser: m.userId == _currentUid,
                                        groupOwnerId: group.ownerId,
                                        onRemove: () => _confirmRemove(context, m),
                                      )),
                                  const SizedBox(height: 24),
                                ],
                                if (participants.isNotEmpty) ...[
                                  Text('PARTICIPANTS (${participants.length})', style: const TextStyle(color: Color(0xFF607D8B), fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1.2)),
                                  const SizedBox(height: 16),
                                  ...participants.map((m) => _MemberTile(
                                        member: m,
                                        isOwner: isOwner,
                                        isCurrentUser: m.userId == _currentUid,
                                        groupOwnerId: group.ownerId,
                                        onRemove: () => _confirmRemove(context, m),
                                      )),
                                ],
                                const SizedBox(height: 40),
                              ],
                            ),
                          ),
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Remove Member', style: AppTextStyles.headlineMedium),
        content: Text(
          'Remove ${member.displayName ?? "this member"} from the group?',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Remove',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<GroupBloc>().add(GroupMemberRemoveRequested(
            groupId: widget.groupId,
            userId: member.userId,
          ));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${member.displayName ?? 'Member'} removed')),
      );
    }
  }
}

class _MemberTile extends StatelessWidget {
  final MemberModel member;
  final bool isOwner;
  final bool isCurrentUser;
  final String groupOwnerId;
  final VoidCallback onRemove;

  const _MemberTile({
    required this.member,
    required this.isOwner,
    required this.isCurrentUser,
    required this.groupOwnerId,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final isGroupOwner = member.userId == groupOwnerId;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isGroupOwner ? AppColors.primary.withOpacity(0.3) : Colors.transparent,
          width: 2,
        ),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: EdgeInsets.all(isGroupOwner ? 2 : 0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: isGroupOwner ? Border.all(color: AppColors.primary, width: 2) : null,
                ),
                child: CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.surfaceVariant,
                  backgroundImage: member.avatarUrl != null ? NetworkImage(member.avatarUrl!) : null,
                  child: member.avatarUrl == null
                      ? Text((member.displayName ?? 'U')[0].toUpperCase(), style: const TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold, fontSize: 20))
                      : null,
                ),
              ),
              if (isGroupOwner)
                Positioned(
                  top: -4, right: -4,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                    child: const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    text: (member.displayName == null || member.displayName!.isEmpty || member.displayName == 'Unknown') ? 'SyncUp User' : member.displayName!,
                    style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 16),
                    children: [
                      if (isCurrentUser)
                        const TextSpan(text: ' (You)', style: TextStyle(fontWeight: FontWeight.normal))
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  isGroupOwner || isCurrentUser ? 'Live tracking: Active' : 'Offline',
                  style: const TextStyle(color: Color(0xFF7F8C8D), fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isGroupOwner ? AppColors.primary.withOpacity(0.1) : const Color(0xFFE8F0FE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              isGroupOwner ? 'OWNER' : 'MEMBER',
              style: TextStyle(
                color: isGroupOwner ? AppColors.primary : const Color(0xFF1A73E8),
                fontWeight: FontWeight.bold,
                fontSize: 12,
                letterSpacing: 0.5,
              ),
            ),
          ),
          if (isOwner && !isCurrentUser && !isGroupOwner)
            GestureDetector(
              onTap: onRemove,
              child: const Padding(
                padding: EdgeInsets.only(left: 12),
                child: Icon(Icons.remove_circle_outline_rounded, color: AppColors.error, size: 22),
              ),
            ),
        ],
      ),
    );
  }
}