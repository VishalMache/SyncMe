// lib/features/group/screens/manage_members_screen.dart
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
import '../../../core/widgets/empty_state.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)]),
            child: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.secondary, size: 18),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Manage Members',
          style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.w900, color: AppColors.secondary),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: GestureDetector(
            onTap: () {
              // Action to invite members
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFF8A65), Color(0xFFFF6E40)]),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: const Color(0xFFFF8A65).withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 10)),
                ],
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.person_add_rounded, color: Colors.white, size: 20),
                  SizedBox(width: 12),
                  Text('Invite More Members', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 0.5)),
                ],
              ),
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
            return Center(child: Text(state.message));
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

          return Column(
            children: [
              // Search bar
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))],
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    style: AppTextStyles.bodyMedium,
                    decoration: InputDecoration(
                      hintText: 'Search group members...',
                      hintStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted),
                      prefixIcon: const Icon(Icons.search_rounded, color: AppColors.secondary, size: 22),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ),

              // Members List
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    context.read<GroupBloc>().add(GroupLoadRequested(widget.groupId));
                  },
                  child: members.isEmpty
                      ? EmptyState(
                          icon: Icons.search_off_rounded,
                          title: _searchQuery.isEmpty ? 'No Members' : 'No Results',
                          subtitle: _searchQuery.isEmpty ? 'Invite members to join this group.' : 'No members match "$_searchQuery".',
                        )
                      : ListView(
                          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          children: [
                            if (groupAdmins.isNotEmpty) ...[
                              _buildSectionHeader('GROUP ADMINS'),
                              const SizedBox(height: 16),
                              ...groupAdmins.map((m) => _MemberTile(
                                member: m,
                                isOwner: isOwner,
                                isCurrentUser: m.userId == _currentUid,
                                groupOwnerId: group.ownerId,
                                onRemove: () => _confirmRemove(context, m),
                              )),
                              const SizedBox(height: 32),
                            ],
                            if (participants.isNotEmpty) ...[
                              _buildSectionHeader('PARTICIPANTS (${participants.length})'),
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
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: AppTextStyles.labelSmall.copyWith(
        color: AppColors.secondary.withOpacity(0.5),
        fontWeight: FontWeight.w900,
        letterSpacing: 2.0,
      ),
    );
  }

  Future<void> _confirmRemove(BuildContext context, MemberModel member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Remove Member', style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.w900)),
        content: Text('Remove ${member.displayName ?? "this member"} from the group?', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(color: AppColors.onSurfaceMuted, fontWeight: FontWeight.bold))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<GroupBloc>().add(GroupMemberRemoveRequested(groupId: widget.groupId, userId: member.userId));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${member.displayName ?? 'Member'} removed')));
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
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))],
        border: isGroupOwner ? Border.all(color: AppColors.primary.withOpacity(0.2), width: 1.5) : null,
      ),
      child: Row(
        children: [
          // Avatar
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 56, height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.background,
                  border: Border.all(color: isGroupOwner ? AppColors.primary : Colors.white, width: 2),
                ),
                child: ClipOval(
                  child: member.avatarUrl != null 
                    ? Image.network(member.avatarUrl!, fit: BoxFit.cover) 
                    : Center(child: Text((member.displayName ?? 'U')[0].toUpperCase(), style: AppTextStyles.headlineSmall.copyWith(color: AppColors.secondary, fontWeight: FontWeight.w900, fontSize: 20))),
                ),
              ),
              if (isGroupOwner)
                Positioned(
                  top: -2, right: -2,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                    child: const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 10),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (member.displayName == null || member.displayName!.isEmpty || member.displayName == 'Unknown') ? 'SyncUp User' : member.displayName!,
                  style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w900, color: AppColors.secondary),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(width: 6, height: 6, decoration: BoxDecoration(color: isGroupOwner || isCurrentUser ? AppColors.success : AppColors.onSurfaceMuted.withOpacity(0.3), shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(
                      isGroupOwner || isCurrentUser ? 'Live Status: Active' : 'Offline',
                      style: AppTextStyles.labelSmall.copyWith(color: AppColors.onSurfaceMuted, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isGroupOwner ? AppColors.primary.withOpacity(0.1) : AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              isGroupOwner ? 'OWNER' : 'MEMBER',
              style: TextStyle(color: isGroupOwner ? AppColors.primary : AppColors.onSurfaceMuted, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 1.0),
            ),
          ),
          // Actions
          if (isOwner && !isCurrentUser && !isGroupOwner) ...[
            const SizedBox(width: 12),
            GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: AppColors.error.withOpacity(0.1), shape: BoxShape.circle),
                child: const Icon(Icons.remove_circle_rounded, color: AppColors.error, size: 18),
              ),
            ),
          ],
        ],
      ),
    );
  }
}