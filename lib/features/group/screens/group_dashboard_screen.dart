// lib/features/group/screens/group_dashboard_screen.dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import '../bloc/group_bloc.dart';
import '../model/group_model.dart';
import '../model/member_model.dart';
import '../../room/bloc/room_bloc.dart';
import '../../room/model/room_model.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';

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
    final confirm = await lakeConfirm(
      context,
      title: 'Delete this trip?',
      text:
          'Are you sure you want to delete this trip and all its history? This action cannot be undone.',
      yes: 'Delete',
      danger: true,
    );
    if (confirm && mounted) {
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
            } else if (state is GroupDeleted && state.groupId == widget.groupId) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Group deleted successfully')),
              );
              context.go('/home');
            } else if (state is GroupLeft && state.groupId == widget.groupId) {
              context.go('/home');
            } else if (state is GroupError && _group == null) {
              setState(() {
                _groupError = state.message;
                _isLoadingGroup = false;
              });
            }
          },
        ),
        BlocListener<RoomBloc, RoomState>(
          listener: (context, state) {
            if (state is RoomCreated && state.room.groupId == widget.groupId) {
              context.read<RoomBloc>().add(GroupRoomsLoadRequested(widget.groupId));
            }
            if (state is GroupRoomsLoaded) {
              setState(() {
                _rooms = state.rooms.where((r) => r.groupId == widget.groupId).toList();
              });
            }
          },
        ),
      ],
      child: LakePage(
        trailing: _group == null
            ? null
            : IconButton(
                onPressed: _showSettingsSheet,
                tooltip: 'Group settings',
                icon: const Icon(LucideIcons.ellipsis,
                    color: AppColors.onSurface, size: 24),
              ),
        bottom: _group == null
            ? null
            : ElevatedButton(
                onPressed: _startTrip,
                child: const Text('Start a trip'),
              ),
        body: _buildBody(),
      ),
    );
  }

  Future<void> _startTrip() async {
    await context.push('/room/create?groupId=${widget.groupId}');
    if (mounted) {
      context.read<RoomBloc>().add(GroupRoomsLoadRequested(widget.groupId));
    }
  }

  /// The owner can delete the group. Everybody else can leave it.
  void _showSettingsSheet() {
    final group = _group;
    if (group == null) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    final isOwner = group.ownerId == uid;
    showLakeSheet(
      context,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Group settings', style: AppTextStyles.headlineMedium),
          const SizedBox(height: 16),
          if (isOwner)
            LakeRow(
              icon: LucideIcons.trash2,
              iconColor: AppColors.error,
              title: 'Delete group',
              subtitle: 'Removes the group for everyone',
              onTap: () async {
                Navigator.pop(ctx);
                final confirm = await lakeConfirm(
                  context,
                  title: 'Delete this group?',
                  text:
                      'Are you sure you want to delete this group? All history, members, and trips will be lost. This cannot be undone.',
                  yes: 'Delete',
                  danger: true,
                );
                if (confirm && mounted) {
                  context
                      .read<GroupBloc>()
                      .add(GroupDeleteRequested(widget.groupId));
                }
              },
            )
          else
            LakeRow(
              icon: LucideIcons.logOut,
              title: 'Leave group',
              subtitle: 'You can join again with the group code',
              onTap: () async {
                Navigator.pop(ctx);
                final confirm = await lakeConfirm(
                  context,
                  title: 'Leave group',
                  text: 'Are you sure you want to leave "${group.name}"?',
                  yes: 'Leave',
                );
                if (confirm && mounted && uid != null) {
                  context.read<GroupBloc>().add(GroupMemberRemoveRequested(
                      groupId: widget.groupId, userId: uid));
                }
              },
            ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_groupError.isNotEmpty) {
      return LakeState(
        icon: LucideIcons.cloudOff,
        title: _groupError,
        action: 'Retry',
        onAction: () {
          setState(() {
            _groupError = '';
            _isLoadingGroup = true;
          });
          context.read<GroupBloc>().add(GroupLoadRequested(widget.groupId));
          context.read<RoomBloc>().add(GroupRoomsLoadRequested(widget.groupId));
        },
      );
    }
    if (_isLoadingGroup || _group == null) {
      return const Center(
          child: CircularProgressIndicator(color: AppColors.primary));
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

  /// Opens a page of this group and loads the group again on return.
  Future<void> _open(BuildContext context, String page) async {
    await context.push('/group/${group.id}/$page');
    if (context.mounted) {
      context.read<GroupBloc>().add(GroupLoadRequested(group.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted =
        AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted);
    final members = '$memberCount ${memberCount == 1 ? 'member' : 'members'}';

    return RefreshIndicator(
      onRefresh: () async {
        context.read<GroupBloc>().add(GroupLoadRequested(group.id));
        context.read<RoomBloc>().add(GroupRoomsLoadRequested(group.id));
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 4, bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox.square(
                      dimension: 64,
                      child: LakeCover(
                          url: group.avatarUrl,
                          id: group.id,
                          name: group.name,
                          radius: 18),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(group.name,
                              style: AppTextStyles.displayMedium,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 2),
                          Text(members, style: muted),
                        ],
                      ),
                    ),
                  ],
                ),
                if (group.description != null &&
                    group.description!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(group.description!,
                      style: AppTextStyles.bodyLarge,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _quiet(LucideIcons.userPlus, 'Invite',
                          () => _open(context, 'invite')),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _quiet(LucideIcons.users, 'Members',
                          () => _open(context, 'members')),
                    ),
                  ],
                ),
                // Tap the line to copy the code without opening the invite page.
                if (group.inviteCode != null)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: group.inviteCode!));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Invite code copied'),
                            duration: Duration(seconds: 1)),
                      );
                    },
                    child: SizedBox(
                      height: 48,
                      child: Row(
                        children: [
                          Text('Group code ', style: muted),
                          Flexible(
                            child: Text(group.inviteCode!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.labelLarge
                                    .copyWith(letterSpacing: 1.5)),
                          ),
                          const SizedBox(width: 8),
                          const Icon(LucideIcons.copy,
                              size: 16,
                              color: AppColors.onSurfaceMuted,
                              semanticLabel: 'Copy code'),
                        ],
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 20),
                const SizedBox(height: 12),
                const LakeLabel('Trips'),
              ],
            ),
          ),
          ..._buildRoomList(context),
        ],
      ),
    );
  }

  Widget _quiet(IconData icon, String label, VoidCallback onTap) =>
      ElevatedButton.icon(
        onPressed: onTap,
        style: LakeButtons.quiet.copyWith(
            minimumSize: const WidgetStatePropertyAll(Size(0, 52))),
        icon: Icon(icon, size: 20),
        label: Text(label),
      );

  List<Widget> _buildRoomList(BuildContext context) {
    if (rooms.isNotEmpty) return _roomRows(rooms);
    return [
      BlocBuilder<RoomBloc, RoomState>(
        buildWhen: (prev, curr) => curr is GroupRoomsLoaded,
        builder: (context, state) {
          if (state is GroupRoomsLoaded) {
            final filtered =
                state.rooms.where((r) => r.groupId == group.id).toList();
            if (filtered.isNotEmpty) {
              return Column(children: _roomRows(filtered));
            }
          }
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Text(
                'No trips yet. Start one to see each other on a live map.',
                style: AppTextStyles.bodyLarge
                    .copyWith(color: AppColors.onSurfaceMuted)),
          );
        },
      ),
    ];
  }

  List<Widget> _roomRows(List<RoomModel> roomList) {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    // Live trips first, then the ones not started, then the ended ones.
    const order = ['active', 'pending'];
    int rank(RoomModel r) {
      final i = order.indexOf(r.status);
      return i < 0 ? order.length : i;
    }

    final sorted = [
      for (var i = 0; i <= order.length; i++)
        ...roomList.where((r) => rank(r) == i),
    ];
    return [
      for (final (i, room) in sorted.indexed) ...[
        if (i > 0) const Divider(indent: 20, endIndent: 20),
        _TripRow(
          room: room,
          onDelete: {room.createdBy, group.ownerId}.contains(uid)
              ? () => onDeleteRoom(room.id)
              : null,
        ),
      ],
    ];
  }
}

class _TripRow extends StatelessWidget {
  final RoomModel room;
  final VoidCallback? onDelete;

  const _TripRow({required this.room, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final live = room.status == 'active';
    final ended = room.status == 'ended';
    final meta = live
        ? 'Live now'
        : !ended
            ? 'Not started'
            : room.endedAt == null
                ? 'Ended'
                : 'Ended · ${DateFormat('d MMM').format(room.endedAt!.toLocal())}';
    return InkWell(
      onTap: () => _handleTap(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: EdgeInsets.only(
              left: 20, right: onDelete != null && ended ? 8 : 20),
          child: Row(
            children: [
              // Green: live. Hollow: not started. Grey: ended.
              Container(
                width: 12, height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: live
                      ? AppColors.success
                      : ended
                          ? AppColors.border
                          : AppColors.background,
                  border: Border.all(
                      width: 2,
                      color: live ? AppColors.success : AppColors.border),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(room.name,
                        style:
                            AppTextStyles.headlineSmall.copyWith(fontSize: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(meta,
                        style: AppTextStyles.bodySmall.copyWith(
                            color: live
                                ? AppColors.success
                                : AppColors.onSurfaceMuted,
                            fontWeight: live ? FontWeight.w600 : null)),
                  ],
                ),
              ),
              if (onDelete != null && ended)
                IconButton(
                  onPressed: onDelete,
                  tooltip: 'Delete trip',
                  icon: const Icon(LucideIcons.trash2,
                      color: AppColors.onSurfaceMuted, size: 20),
                ),
              if (!(onDelete != null && ended))
                const Icon(LucideIcons.chevronRight,
                    color: AppColors.onSurfaceMuted, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _handleTap(BuildContext context) async {
    if (room.status == 'ended') {
      await context.push('/room/${room.id}/history?roomName=${Uri.encodeComponent(room.name)}');
    } else {
      await context.push('/room/${room.id}/lobby');
    }
    if (context.mounted) {
      context.read<RoomBloc>().add(GroupRoomsLoadRequested(room.groupId));
    }
  }
}
