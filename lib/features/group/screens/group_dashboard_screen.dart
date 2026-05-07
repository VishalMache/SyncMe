// lib/features/group/screens/group_dashboard_screen.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../bloc/group_bloc.dart';
import '../model/group_model.dart';
import '../model/member_model.dart';
import '../../room/bloc/room_bloc.dart';
import '../../room/model/room_model.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_radii.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_badges.dart';

class GroupDashboardScreen extends StatefulWidget {
  final String groupId;
  const GroupDashboardScreen({super.key, required this.groupId});

  @override
  State<GroupDashboardScreen> createState() => _GroupDashboardScreenState();
}

class _GroupDashboardScreenState extends State<GroupDashboardScreen> {
  GroupModel? _group;
  List<MemberModel> _members = [];
  List<RoomModel> _rooms = [];
  bool _isLoadingGroup = true;
  String _groupError = '';

  @override
  void initState() {
    super.initState();
    context.read<GroupBloc>().add(GroupLoadRequested(widget.groupId));
    context.read<RoomBloc>().add(GroupRoomsLoadRequested(widget.groupId));
  }

  Future<void> _deleteRoom(String roomId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderL),
        title: Text('Delete History', style: AppTextStyles.headlineMedium),
        content: Text(
          'Are you sure you want to delete this room and all its history? This action cannot be undone.',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: AppColors.onSurfaceMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderM),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      setState(() {
        _rooms = _rooms.where((r) => r.id != roomId).toList();
      });
      context.read<RoomBloc>().add(RoomDeleteRequested(roomId: roomId, groupId: widget.groupId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<GroupBloc, GroupState>(
          listener: (context, state) {
            if (state is GroupLoaded && state.group.id == widget.groupId) {
              setState(() {
                _group = state.group;
                _members = state.members;
                _isLoadingGroup = false;
                _groupError = '';
              });
            } else if (state is GroupError) {
              setState(() {
                _groupError = state.message;
                _isLoadingGroup = false;
              });
            }
          },
        ),
        BlocListener<RoomBloc, RoomState>(
          listener: (context, state) {
            if (state is GroupRoomsLoaded) {
              setState(() {
                _rooms = state.rooms.where((r) => r.groupId == widget.groupId).toList();
              });
            }
          },
        ),
      ],
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_groupError.isNotEmpty) {
      return Scaffold(
        appBar: AppBar(backgroundColor: AppColors.secondary, foregroundColor: Colors.white),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 48),
              const SizedBox(height: AppSizes.spacingM),
              Text(_groupError, style: AppTextStyles.bodyMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSizes.spacingM),
              AppButton.primary(
                label: 'Retry',
                onPressed: () {
                  setState(() {
                    _groupError = '';
                    _isLoadingGroup = true;
                  });
                  context.read<GroupBloc>().add(GroupLoadRequested(widget.groupId));
                  context.read<RoomBloc>().add(GroupRoomsLoadRequested(widget.groupId));
                },
              ),
            ],
          ),
        ),
      );
    }
    if (_isLoadingGroup || _group == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.secondary,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: ShimmerLoading.cardWithList(),
      );
    }
    return _GroupDashboard(
      group: _group!,
      memberCount: _members.length,
      rooms: _rooms,
      onDeleteRoom: _deleteRoom,
    );
  }
}

class _GroupDashboard extends StatelessWidget {
  final GroupModel group;
  final int memberCount;
  final List<RoomModel> rooms;
  final Future<void> Function(String roomId) onDeleteRoom;

  const _GroupDashboard({
    required this.group,
    required this.memberCount,
    required this.rooms,
    required this.onDeleteRoom,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.secondary.withOpacity(0.8),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          ),
          onPressed: () => context.pop(),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          context.read<GroupBloc>().add(GroupLoadRequested(group.id));
          context.read<RoomBloc>().add(GroupRoomsLoadRequested(group.id));
        },
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverToBoxAdapter(
              child: _buildGroupInfoCard(context),
            ),
            SliverToBoxAdapter(
              child: _buildActionRow(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.spacingL),
              sliver: SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSizes.spacingM),
                  child: Text(
                    'Active & Past Rooms',
                    style: AppTextStyles.headlineMedium.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
            _buildRoomList(context),
          ],
        ),
      ),
    );
  }



  Widget _buildGroupInfoCard(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.spacingL),
      child: Container(
        margin: const EdgeInsets.only(top: AppSizes.spacingM),
        padding: const EdgeInsets.all(AppSizes.spacingL),
        decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.borderXL,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                  image: group.avatarUrl != null
                      ? DecorationImage(
                          image: NetworkImage(group.avatarUrl!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: group.avatarUrl == null
                    ? const Icon(Icons.group_rounded, size: 40, color: AppColors.primary)
                    : null,
              ),
              const SizedBox(height: AppSizes.spacingS),
              Text(
                group.name,
                style: AppTextStyles.displayLarge.copyWith(fontSize: 26, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              if (group.description != null && group.description!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  group.description!,
                  style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: AppSizes.spacingL),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildStatPill(Icons.people_rounded, '$memberCount / ${group.maxMembers} Members'),
                  if (group.inviteCode != null) ...[
                    const SizedBox(width: AppSizes.spacingM),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: group.inviteCode!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Invite code copied!')),
                        );
                      },
                      child: _buildStatPill(Icons.copy_rounded, 'Code: ${group.inviteCode}'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildStatPill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(text, style: AppTextStyles.labelSmall.copyWith(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildActionRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.spacingL, AppSizes.spacingM, AppSizes.spacingL, AppSizes.spacingXL),
      child: Row(
          children: [
            Expanded(
              child: _buildActionButton(
                context,
                icon: Icons.add_location_alt_rounded,
                label: 'New Room',
                isPrimary: true,
                onTap: () async {
                  await context.push('/room/create?groupId=${group.id}');
                  if (context.mounted) {
                    context.read<RoomBloc>().add(GroupRoomsLoadRequested(group.id));
                  }
                },
              ),
            ),
            const SizedBox(width: AppSizes.spacingM),
            Expanded(
              child: _buildActionButton(
                context,
                icon: Icons.person_add_alt_1_rounded,
                label: 'Invite',
                isPrimary: false,
                onTap: () async {
                  await context.push('/group/${group.id}/invite');
                  if (context.mounted) {
                    context.read<GroupBloc>().add(GroupLoadRequested(group.id));
                  }
                },
              ),
            ),
            const SizedBox(width: AppSizes.spacingM),
            Expanded(
              child: _buildActionButton(
                context,
                icon: Icons.group_rounded,
                label: 'Members',
                isPrimary: false,
                onTap: () async {
                  await context.push('/group/${group.id}/members');
                  if (context.mounted) {
                    context.read<GroupBloc>().add(GroupLoadRequested(group.id));
                  }
                },
              ),
            ),
          ],
        ),
    );
  }

  Widget _buildActionButton(BuildContext context, {required IconData icon, required String label, required bool isPrimary, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.borderL,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isPrimary ? AppColors.primary : AppColors.surface,
          borderRadius: AppRadii.borderL,
          border: isPrimary ? null : Border.all(color: AppColors.border.withOpacity(0.3)),
          boxShadow: [
            if (isPrimary)
              BoxShadow(
                color: AppColors.primary.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            else
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: isPrimary ? Colors.white : AppColors.secondary, size: 24),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTextStyles.labelSmall.copyWith(
                color: isPrimary ? Colors.white : AppColors.secondary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomList(BuildContext context) {
    if (rooms.isEmpty) {
      return BlocBuilder<RoomBloc, RoomState>(
        buildWhen: (prev, curr) => curr is GroupRoomsLoaded,
        builder: (context, state) {
          if (state is GroupRoomsLoaded) {
            final filtered = state.rooms.where((r) => r.groupId == group.id).toList();
            if (filtered.isNotEmpty) return _roomListSliver(context, filtered);
          }
          return SliverToBoxAdapter(child: _emptyRoomsCard());
        },
      );
    }
    return _roomListSliver(context, rooms);
  }

  Widget _emptyRoomsCard() {
    return Padding(
      padding: const EdgeInsets.all(AppSizes.spacingL),
      child: Container(
        padding: const EdgeInsets.all(AppSizes.spacingXL),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadii.borderL,
          border: Border.all(color: AppColors.border.withOpacity(0.4), style: BorderStyle.solid),
        ),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.explore_off_rounded, size: 64, color: AppColors.onSurfaceMuted.withOpacity(0.5)),
              const SizedBox(height: AppSizes.spacingM),
              Text(
                'No active rooms.',
                style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Tap "New Room" to start a trek session.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roomListSliver(BuildContext context, List<RoomModel> roomList) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(AppSizes.spacingL, 0, AppSizes.spacingL, 100),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final room = roomList[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSizes.spacingM),
              child: _buildRoomCard(context, room),
            );
          },
          childCount: roomList.length,
        ),
      ),
    );
  }

  Widget _buildRoomCard(BuildContext context, RoomModel room) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.borderL,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.borderL,
          onTap: () async {
            if (room.status == 'ended') {
              await context.push('/room/${room.id}/history?roomName=${Uri.encodeComponent(room.name)}');
            } else {
              await context.push('/room/${room.id}/lobby');
            }
            if (context.mounted) {
              context.read<RoomBloc>().add(GroupRoomsLoadRequested(group.id));
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.spacingM),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: room.status == 'active' 
                        ? AppColors.success.withOpacity(0.1) 
                        : AppColors.surfaceVariant,
                    borderRadius: AppRadii.borderM,
                  ),
                  child: Icon(
                    Icons.map_rounded,
                    color: room.status == 'active' ? AppColors.success : AppColors.primary,
                    size: 28,
                  ),
                ),
                const SizedBox(width: AppSizes.spacingM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(room.name, style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      if (room.roomCode != null)
                        Text('Code: ${room.roomCode}', style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceMuted)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    AppStatusBadge(status: room.status),
                    if (room.status == 'ended') ...[
                      const SizedBox(height: AppSizes.spacingXS),
                      InkWell(
                        onTap: () => onDeleteRoom(room.id),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(color: AppColors.error.withOpacity(0.1), shape: BoxShape.circle),
                          child: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 16),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: AppSizes.spacingXS),
                      const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.onSurfaceMuted, size: 14),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
