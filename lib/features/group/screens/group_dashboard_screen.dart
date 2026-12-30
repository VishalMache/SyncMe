// lib/features/group/screens/group_dashboard_screen.dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import '../bloc/group_bloc.dart';
import '../model/group_model.dart';
import '../model/member_model.dart';
import '../../room/bloc/room_bloc.dart';
import '../../room/model/room_model.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';

/// Sheet that asks before something is deleted. Gives true on "Delete".
Future<bool?> _confirmDelete(BuildContext context,
    {required String title, required String text}) {
  return showLakeSheet<bool>(
    context,
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: AppTextStyles.displayMedium),
        const SizedBox(height: 8),
        Text(text,
            style: AppTextStyles.bodyLarge
                .copyWith(color: AppColors.onSurfaceMuted)),
        const SizedBox(height: 20),
        ElevatedButton(
          style: LakeButtons.danger,
          onPressed: () => Navigator.pop(sheet, true),
          child: const Text('Delete'),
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
}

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
    final confirm = await _confirmDelete(
      context,
      title: 'Delete History',
      text:
          'Are you sure you want to delete this trip and all its history? This action cannot be undone.',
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
      child: LakePage(title: 'Group', body: _buildBody()),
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

  Future<void> _startTrip(BuildContext context) async {
    await context.push('/room/create?groupId=${group.id}');
    if (context.mounted) {
      context.read<RoomBloc>().add(GroupRoomsLoadRequested(group.id));
    }
  }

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
        AppTextStyles.bodyLarge.copyWith(color: AppColors.onSurfaceMuted);
    final members = '$memberCount ${memberCount == 1 ? 'member' : 'members'}';

    return RefreshIndicator(
      onRefresh: () async {
        context.read<GroupBloc>().add(GroupLoadRequested(group.id));
        context.read<RoomBloc>().add(GroupRoomsLoadRequested(group.id));
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: AspectRatio(
              aspectRatio: 35 / 24,
              child: LakeArt.image(group.avatarUrl, LakeArt.cover(group.id)),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(group.name,
                    style: AppTextStyles.displayLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ),
              IconButton(
                onPressed: () => _showSettingsSheet(context),
                tooltip: 'Group Settings',
                icon: const Icon(LucideIcons.settings,
                    color: AppColors.onSurface, size: 24),
              ),
            ],
          ),
          if (group.description != null && group.description!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(group.description!,
                style: muted, maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
          // Member count and invite code. Tap the line to copy the code.
          InkWell(
            onTap: group.inviteCode == null
                ? null
                : () {
                    Clipboard.setData(ClipboardData(text: group.inviteCode!));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Invite code copied!'),
                          duration: Duration(seconds: 1)),
                    );
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                group.inviteCode == null
                    ? members
                    : '$members · ${group.inviteCode}',
                style: muted,
              ),
            ),
          ),
          const SizedBox(height: 4),
          ElevatedButton.icon(
            onPressed: () => _startTrip(context),
            icon: const Icon(LucideIcons.plus, size: 20),
            label: const Text('Start Trip'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _open(context, 'invite'),
                  icon: const Icon(LucideIcons.share2, size: 20),
                  label: const Text('Invite'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _open(context, 'members'),
                  icon: const Icon(LucideIcons.users, size: 20),
                  label: const Text('Members'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text('Trips', style: AppTextStyles.headlineMedium),
          const SizedBox(height: 12),
          ..._buildRoomList(context),
        ],
      ),
    );
  }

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
          return LakeCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No trips yet', style: AppTextStyles.headlineMedium),
                const SizedBox(height: 8),
                Text('Start your first trip to see each other on a live map.',
                    style: AppTextStyles.bodyLarge
                        .copyWith(color: AppColors.onSurfaceMuted)),
              ],
            ),
          );
        },
      ),
    ];
  }

  List<Widget> _roomRows(List<RoomModel> roomList) {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    return [
      for (final room in roomList)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _RoomCard(
            room: room,
            onDelete: {room.createdBy, group.ownerId}.contains(uid)
                ? () => onDeleteRoom(room.id)
                : null,
          ),
        ),
    ];
  }

  void _showSettingsSheet(BuildContext context) {
    showLakeSheet(
      context,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Group Settings', style: AppTextStyles.displayMedium),
          const SizedBox(height: 16),
          LakeRow(
            color: AppColors.row,
            icon: LucideIcons.trash2,
            iconColor: AppColors.error,
            title: 'Delete Group',
            subtitle: 'Permanently remove this group',
            onTap: () async {
              Navigator.pop(ctx);
              final confirm = await _confirmDelete(
                context,
                title: 'Delete Group',
                text:
                    'Are you sure you want to delete this group? All history, members, and trips will be lost. This cannot be undone.',
              );
              if (confirm == true && context.mounted) {
                context.read<GroupBloc>().add(GroupDeleteRequested(group.id));
              }
            },
          ),
        ],
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  final RoomModel room;
  final VoidCallback? onDelete;

  const _RoomCard({required this.room, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final status = room.status == 'active'
        ? 'LIVE NOW'
        : room.status == 'pending'
            ? 'PENDING'
            : 'FINISHED';
    return LakeRow(
      icon: room.status == 'active'
          ? LucideIcons.radio
          : room.status == 'pending'
              ? LucideIcons.clock
              : LucideIcons.map,
      iconColor: room.status == 'active'
          ? AppColors.success
          : room.status == 'pending'
              ? AppColors.primary
              : AppColors.onSurfaceMuted,
      title: room.name,
      subtitle: room.roomCode == null ? status : '$status · ${room.roomCode}',
      onTap: () => _handleTap(context),
      trailing: onDelete != null && room.status == 'ended'
          ? IconButton(
              onPressed: onDelete,
              tooltip: 'Delete',
              icon: const Icon(LucideIcons.trash2,
                  color: AppColors.error, size: 20),
            )
          : const Icon(LucideIcons.chevronRight,
              color: AppColors.onSurfaceMuted, size: 20),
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
