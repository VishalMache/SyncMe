// lib/features/group/screens/group_dashboard_screen.dart
import 'dart:ui';
import 'dart:math' as math;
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
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_radii.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/empty_state.dart';

class GroupDashboardScreen extends StatefulWidget {
  final String groupId;
  const GroupDashboardScreen({super.key, required this.groupId});

  @override
  State<GroupDashboardScreen> createState() => _GroupDashboardScreenState();
}

class _GroupDashboardScreenState extends State<GroupDashboardScreen> with SingleTickerProviderStateMixin {
  GroupModel? _group;
  List<MemberModel> _members = [];
  List<RoomModel> _rooms = [];
  bool _isLoadingGroup = true;
  String _groupError = '';
  
  late AnimationController _topoController;

  @override
  void initState() {
    super.initState();
    _topoController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();

    context.read<GroupBloc>().add(GroupLoadRequested(widget.groupId));
    context.read<RoomBloc>().add(GroupRoomsLoadRequested(widget.groupId));
  }

  @override
  void dispose() {
    _topoController.dispose();
    super.dispose();
  }

  Future<void> _deleteRoom(String roomId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderL),
        backgroundColor: Colors.white,
        title: Text('Delete History', style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)),
        content: Text(
          'Are you sure you want to delete this trip and all its history? This action cannot be undone.',
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: AppColors.onSurfaceMuted, fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_groupError.isNotEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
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
        backgroundColor: const Color(0xFFF8F9FA),
        body: ShimmerLoading.cardWithList(),
      );
    }
    return _GroupDashboard(
      group: _group!,
      memberCount: _members.length,
      rooms: _rooms,
      onDeleteRoom: _deleteRoom,
      topoAnimation: _topoController,
    );
  }
}

class _GroupDashboard extends StatelessWidget {
  final GroupModel group;
  final int memberCount;
  final List<RoomModel> rooms;
  final Future<void> Function(String roomId) onDeleteRoom;
  final Animation<double> topoAnimation;

  const _GroupDashboard({
    required this.group,
    required this.memberCount,
    required this.rooms,
    required this.onDeleteRoom,
    required this.topoAnimation,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: RefreshIndicator(
        onRefresh: () async {
          context.read<GroupBloc>().add(GroupLoadRequested(group.id));
          context.read<RoomBloc>().add(GroupRoomsLoadRequested(group.id));
        },
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            // ── Immersive Header ──
            _buildSliverHeader(context),

            // ── Action Grid ──
            SliverToBoxAdapter(
              child: _buildActionGrid(context),
            ),

            // ── Room List Header ──
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    children: [
                      Text(
                        'Trips',
                        style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.w800, color: AppColors.secondary),
                      ),
                      const Spacer(),
                      Text(
                        '${rooms.length} Total',
                        style: AppTextStyles.labelSmall.copyWith(color: AppColors.onSurfaceMuted, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Room List ──
            _buildRoomList(context),
            
            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverHeader(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 280,
      pinned: true,
      backgroundColor: AppColors.secondary,
      elevation: 0,
      leading: IconButton(
        icon: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
        ),
        onPressed: () => context.pop(),
      ),
      actions: [
        IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.settings_rounded, color: Colors.white, size: 20),
          ),
          onPressed: () => _showSettingsSheet(context),
        ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Gradient Background
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF2C3E50), Color(0xFF1A252F)],
                ),
              ),
            ),
            // Topographic Lines
            AnimatedBuilder(
              animation: topoAnimation,
              builder: (context, child) {
                return CustomPaint(
                  painter: _TopoPainter(animationValue: topoAnimation.value, color: Colors.white.withOpacity(0.03)),
                );
              },
            ),
            // Content
            SafeArea(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 40),
                  // Avatar with Glow
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 100, height: 100,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary.withOpacity(0.2),
                        ),
                      ),
                      Container(
                        width: 85, height: 85,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          image: group.avatarUrl != null
                              ? DecorationImage(image: NetworkImage(group.avatarUrl!), fit: BoxFit.cover)
                              : null,
                        ),
                        child: group.avatarUrl == null
                            ? const Icon(Icons.group_rounded, size: 40, color: Colors.white)
                            : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    group.name,
                    style: AppTextStyles.headlineSmall.copyWith(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24),
                  ),
                  if (group.description != null && group.description!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 40),
                      child: Text(
                        group.description!,
                        style: AppTextStyles.bodySmall.copyWith(color: Colors.white.withOpacity(0.7)),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  // Stats Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildHeaderStat(Icons.people_rounded, '$memberCount ${memberCount == 1 ? 'member' : 'members'}'),
                      const SizedBox(width: 12),
                      if (group.inviteCode != null)
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: group.inviteCode!));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Invite code copied!'), duration: Duration(seconds: 1)),
                            );
                          },
                          child: _buildHeaderStat(Icons.vpn_key_rounded, group.inviteCode!),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderStat(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
        ],
      ),
    );
  }

  Widget _buildActionGrid(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Row(
        children: [
          // New Room - Primary
          Expanded(
            flex: 2,
            child: _ActionCard(
              icon: Icons.add_location_alt_rounded,
              label: 'Start Trip',
              isPrimary: true,
              onTap: () async {
                await context.push('/room/create?groupId=${group.id}');
                if (context.mounted) {
                  context.read<RoomBloc>().add(GroupRoomsLoadRequested(group.id));
                }
              },
            ),
          ),
          const SizedBox(width: 12),
          // Invite
          Expanded(
            child: _ActionCard(
              icon: Icons.person_add_rounded,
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
          const SizedBox(width: 12),
          // Members
          Expanded(
            child: _ActionCard(
              icon: Icons.groups_rounded,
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

  Widget _buildRoomList(BuildContext context) {
    if (rooms.isEmpty) {
      return BlocBuilder<RoomBloc, RoomState>(
        buildWhen: (prev, curr) => curr is GroupRoomsLoaded,
        builder: (context, state) {
          if (state is GroupRoomsLoaded) {
            final filtered = state.rooms.where((r) => r.groupId == group.id).toList();
            if (filtered.isNotEmpty) return _roomListSliver(context, filtered);
          }
          return SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.map_outlined,
              title: 'No trips yet',
              subtitle: 'Start your first trip to see each other on a live map.',
              actionLabel: 'Start Trip',
              onAction: () async {
                await context.push('/room/create?groupId=${group.id}');
                if (context.mounted) {
                  context.read<RoomBloc>().add(GroupRoomsLoadRequested(group.id));
                }
              },
            ),
          );
        },
      );
    }
    return _roomListSliver(context, rooms);
  }

  Widget _roomListSliver(BuildContext context, List<RoomModel> roomList) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final room = roomList[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _RoomCard(
                room: room,
                onDelete: {room.createdBy, group.ownerId}.contains(Supabase.instance.client.auth.currentUser?.id)
                    ? () => onDeleteRoom(room.id)
                    : null,
              ),
            );
          },
          childCount: roomList.length,
        ),
      ),
    );
  }

  void _showSettingsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            Text('Group Settings', style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            ListTile(
              onTap: () async {
                Navigator.pop(ctx);
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (dialogCtx) => AlertDialog(
                    shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderL),
                    backgroundColor: Colors.white,
                    title: Text('Delete Group', style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.error)),
                    content: Text(
                      'Are you sure you want to delete this group? All history, members, and trips will be lost. This cannot be undone.',
                      style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogCtx, false),
                        child: const Text('Cancel', style: TextStyle(color: AppColors.onSurfaceMuted, fontWeight: FontWeight.bold)),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.error,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => Navigator.pop(dialogCtx, true),
                        child: const Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                );
                if (confirm == true && context.mounted) {
                  context.read<GroupBloc>().add(GroupDeleteRequested(group.id));
                }
              },
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
              ),
              title: Text(
                'Delete Group',
                style: AppTextStyles.labelLarge.copyWith(color: AppColors.error, fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'Permanently remove this group',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isPrimary;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.label,
    required this.isPrimary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: isPrimary ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            if (isPrimary)
              BoxShadow(color: AppColors.primary.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 6))
            else
              BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4)),
          ],
          border: isPrimary ? null : Border.all(color: Colors.black.withOpacity(0.05)),
        ),
        child: Column(
          children: [
            Icon(icon, color: isPrimary ? Colors.white : AppColors.secondary, size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              style: AppTextStyles.labelSmall.copyWith(
                color: isPrimary ? Colors.white : AppColors.secondary,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
          ],
        ),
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
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => _handleTap(context),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                // Room Icon with Dynamic Border
                Container(
                  width: 60, height: 60,
                  decoration: BoxDecoration(
                    color: room.status == 'active'
                        ? const Color(0xFF2ECC71).withOpacity(0.1)
                        : room.status == 'pending'
                            ? AppColors.primary.withOpacity(0.1)
                            : const Color(0xFFF8F9FA),
                    borderRadius: BorderRadius.circular(18),
                    border: room.status == 'active'
                        ? Border.all(color: const Color(0xFF2ECC71).withOpacity(0.3))
                        : room.status == 'pending'
                            ? Border.all(color: AppColors.primary.withOpacity(0.3))
                            : null,
                  ),
                  child: Icon(
                    room.status == 'active'
                        ? Icons.sensors_rounded
                        : room.status == 'pending'
                            ? Icons.schedule_rounded
                            : Icons.map_rounded,
                    color: room.status == 'active'
                        ? const Color(0xFF2ECC71)
                        : room.status == 'pending'
                            ? AppColors.primary
                            : AppColors.onSurfaceMuted,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(room.name, style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.w800, fontSize: 17)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (room.roomCode != null) ...[
                            Text('Code: ${room.roomCode}', style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceMuted, fontSize: 11)),
                            const SizedBox(width: 8),
                            Container(width: 4, height: 4, decoration: BoxDecoration(color: AppColors.onSurfaceMuted.withOpacity(0.3), shape: BoxShape.circle)),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            room.status == 'active'
                                ? 'LIVE NOW'
                                : room.status == 'pending'
                                    ? 'PENDING'
                                    : 'FINISHED',
                            style: TextStyle(
                              color: room.status == 'active'
                                  ? const Color(0xFF2ECC71)
                                  : room.status == 'pending'
                                      ? AppColors.primary
                                      : AppColors.onSurfaceMuted,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Action / Status Badge
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (onDelete != null && room.status == 'ended')
                      IconButton(
                        onPressed: onDelete,
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(color: AppColors.error.withOpacity(0.1), shape: BoxShape.circle),
                          child: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 16),
                        ),
                      )
                    else
                      const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.onSurfaceMuted, size: 14),
                  ],
                ),
              ],
            ),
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

class _TopoPainter extends CustomPainter {
  final double animationValue;
  final Color color;

  _TopoPainter({required this.animationValue, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final centerX = size.width / 2;
    final centerY = size.height / 2;

    for (int i = 1; i <= 8; i++) {
      final path = Path();
      final radius = (i * 40.0) + (animationValue * 40.0);
      
      for (int angle = 0; angle < 360; angle += 5) {
        final radian = angle * math.pi / 180;
        final distortion = 10 * math.sin(radian * 4 + animationValue * math.pi * 2);
        final x = centerX + (radius + distortion) * math.cos(radian);
        final y = centerY + (radius + distortion) * math.sin(radian);
        
        if (angle == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TopoPainter oldDelegate) => true;
}
