// lib/features/room/screens/room_lobby_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../bloc/room_bloc.dart';
import '../model/room_member_model.dart';
import '../model/room_model.dart';
import '../../location/bloc/location_bloc.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/widgets/app_cards.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_badges.dart';

class RoomLobbyScreen extends StatefulWidget {
  final String roomId;
  const RoomLobbyScreen({super.key, required this.roomId});
  @override
  State<RoomLobbyScreen> createState() => _RoomLobbyScreenState();
}

class _RoomLobbyScreenState extends State<RoomLobbyScreen> {
  late final RoomBloc _roomBloc;

  String get _currentUid =>
      Supabase.instance.client.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _roomBloc = context.read<RoomBloc>();
    _roomBloc.add(RoomLoadRequested(widget.roomId));
    _roomBloc.add(RoomSubscribeRequested(widget.roomId));
  }

  @override
  void dispose() {
    _roomBloc.add(const RoomUnsubscribeRequested());
    super.dispose();
  }

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Room code copied!')),
    );
  }

  void _shareRoom(String code) {
    final link = 'com.syncup.app://join/room/$code';
    Share.share(
      'Join my live SyncUp trek!\n\nRoom Code: $code\nLink: $link',
      subject: 'SyncUp Room Invite',
    );
  }

  Future<bool> _confirmLeave() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Leave Room',
            style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
        content: const Text('Are you sure you want to leave this room?',
            style: TextStyle(fontFamily: 'Poppins')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave',
                style: TextStyle(color: Color(0xFFC0392B))),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<RoomBloc, RoomState>(
      listener: (context, state) {
        if (state is RoomEnded) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Room has ended')),
          );
          // Stop tracking when room ends
          context.read<LocationBloc>().add(
            const LocationTrackingStopped(),
          );
          context.read<LocationBloc>().add(
            const LocationSubscriptionStopped(),
          );
          context.go('/room/${state.room.id}/history?roomName=${Uri.encodeComponent(state.room.name)}');
        } else if (state is RoomLeftState) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Left room successfully')),
          );
          context.read<LocationBloc>().add(
            const LocationTrackingStopped(),
          );
          context.read<LocationBloc>().add(
            const LocationSubscriptionStopped(),
          );
          // Reload recent rooms just in case
          context.read<RoomBloc>().add(const MyRecentRoomsLoadRequested());
          context.go('/home');
        } else if (state is RoomError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: const Color(0xFFC0392B),
            ),
          );
        }
      },
      child: BlocBuilder<RoomBloc, RoomState>(
        builder: (context, state) {
          if (state is RoomLoading || state is RoomInitial) {
            return Scaffold(
              backgroundColor: AppColors.background,
              appBar: AppBar(
                backgroundColor: AppColors.secondary,
                foregroundColor: Colors.white,
              ),
              body: ShimmerLoading.cardWithList(),
            );
          }
          if (state is RoomError) {
            return Scaffold(
              backgroundColor: AppColors.background,
              appBar: AppBar(
                backgroundColor: AppColors.secondary,
                foregroundColor: Colors.white,
              ),
              body: ErrorStateWidget(
                message: state.message,
                onRetry: () => _roomBloc.add(RoomLoadRequested(widget.roomId)),
              ),
            );
          }
          if (state is RoomLoaded) {
            final isCreator = state.room.createdBy == _currentUid;
            return _LobbyBody(
              room: state.room,
              members: state.members,
              isCreator: isCreator,
              currentUid: _currentUid,
              onCopyCode: _copyCode,
              onShareCode: _shareRoom,
              onStart: () => context.read<RoomBloc>().add(RoomStartRequested(state.room.id)),
              onEnd: () => context.read<RoomBloc>().add(RoomEndRequested(state.room.id)),
              onLeave: () async {
                final confirm = await _confirmLeave();
                if (confirm && context.mounted) {
                  context.read<RoomBloc>().add(RoomLeaveRequested(state.room.id));
                }
              },
            );
          }
          return const Scaffold(body: SizedBox.shrink());
        },
      ),
    );
  }
}

class _LobbyBody extends StatelessWidget {
  final RoomModel room;
  final List<RoomMemberModel> members;
  final bool isCreator;
  final String currentUid;
  final void Function(String) onCopyCode;
  final void Function(String) onShareCode;
  final VoidCallback onStart;
  final VoidCallback onEnd;
  final VoidCallback onLeave;

  const _LobbyBody({
    required this.room,
    required this.members,
    required this.isCreator,
    required this.currentUid,
    required this.onCopyCode,
    required this.onShareCode,
    required this.onStart,
    required this.onEnd,
    required this.onLeave,
  });

  Color get _statusColor {
    switch (room.status) {
      case 'active': return const Color(0xFF27AE60);
      case 'ended': return const Color(0xFFC0392B);
      default: return const Color(0xFFFF8A65);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isActive = room.status == 'active';

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
            child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
          ),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (!isCreator)
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                child: const Icon(Icons.exit_to_app_rounded, color: Colors.white, size: 18),
              ),
              onPressed: onLeave,
              tooltip: 'Leave room',
            ),
          if (isCreator && room.status != 'ended')
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                child: const Icon(Icons.stop_circle_outlined, color: Colors.white, size: 18),
              ),
              onPressed: onEnd,
              tooltip: 'End room',
            ),
            const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isCreator && room.status == 'pending')
                GestureDetector(
                  onTap: onStart,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFFFF8A65), Color(0xFFFF6E40)]),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [BoxShadow(color: const Color(0xFFFF8A65).withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 10))],
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24),
                        SizedBox(width: 12),
                        Text('Start Live Tracking', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 0.5)),
                      ],
                    ),
                  ),
                ),
              if (isActive)
                GestureDetector(
                  onTap: () => context.push('/room/${room.id}/map', extra: room),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF27AE60), Color(0xFF2ecc71)]),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [BoxShadow(color: const Color(0xFF27AE60).withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 10))],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 12, height: 12,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.white, blurRadius: 10)]),
                        ),
                        const SizedBox(width: 12),
                        const Text('Open Live Map', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 0.5)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async => context.read<RoomBloc>().add(RoomLoadRequested(room.id)),
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            _buildHeader(),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (room.roomCode != null) ...[
                      _buildCodeCard(),
                      const SizedBox(height: 32),
                    ],
                    Row(
                      children: [
                        Text('MEMBERS', style: AppTextStyles.labelSmall.copyWith(color: AppColors.secondary.withOpacity(0.5), fontWeight: FontWeight.w900, letterSpacing: 2.0)),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.15), borderRadius: BorderRadius.circular(999)),
                          child: Text('${members.length}', style: AppTextStyles.labelMedium.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (members.isEmpty)
                      Center(child: Text('Waiting for members to join...', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted)))
                    else
                      ...members.map((m) => _MemberTile(
                            member: m,
                            isCurrentUser: m.userId == currentUid,
                            isCreator: m.userId == room.createdBy,
                          )),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 70, 24, 30),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2C3E50), Color(0xFF1A252F)],
          ),
          borderRadius: BorderRadius.only(bottomLeft: Radius.circular(40), bottomRight: Radius.circular(40)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: const Icon(Icons.explore_rounded, color: AppColors.primary, size: 36),
            ),
            const SizedBox(height: 24),
            Text(room.name, style: AppTextStyles.headlineMedium.copyWith(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 28), textAlign: TextAlign.center),
            if (room.description != null && room.description!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(room.description!, style: AppTextStyles.bodyMedium.copyWith(color: Colors.white.withOpacity(0.7)), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: _statusColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _statusColor.withOpacity(0.5)),
              ),
              child: Text(room.status.toUpperCase(), style: TextStyle(color: _statusColor, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.5)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCodeCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text('ROOM CODE', style: AppTextStyles.labelSmall.copyWith(color: AppColors.onSurfaceMuted, fontWeight: FontWeight.w900, letterSpacing: 2.0)),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () => onCopyCode(room.roomCode!),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.primary.withOpacity(0.2), style: BorderStyle.solid),
              ),
              child: Text(
                room.roomCode!,
                style: AppTextStyles.displayMedium.copyWith(color: AppColors.primary, fontWeight: FontWeight.w900, letterSpacing: 8.0, fontFamily: 'Courier New'),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ActionChip(icon: Icons.copy_rounded, label: 'Copy', onTap: () => onCopyCode(room.roomCode!)),
              const SizedBox(width: 16),
              _ActionChip(icon: Icons.share_rounded, label: 'Share', onTap: () => onShareCode(room.roomCode!)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionChip({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.secondary),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.secondary)),
          ],
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  final RoomMemberModel member;
  final bool isCurrentUser;
  final bool isCreator;

  const _MemberTile({
    required this.member,
    required this.isCurrentUser,
    required this.isCreator,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
        border: isCurrentUser
            ? Border.all(color: AppColors.primary.withOpacity(0.5), width: 1.5)
            : Border.all(color: Colors.transparent),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.primary.withOpacity(0.1),
            backgroundImage: member.avatarUrl != null ? NetworkImage(member.avatarUrl!) : null,
            child: member.avatarUrl == null
                ? Text(
                    (member.displayName ?? 'U')[0].toUpperCase(),
                    style: AppTextStyles.headlineSmall.copyWith(color: AppColors.primary, fontWeight: FontWeight.w900),
                  )
                : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (member.displayName == null || member.displayName!.isEmpty || member.displayName == 'Unknown') ? 'SyncUp User' : member.displayName!,
                  style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w800, color: AppColors.secondary),
                ),
                if (isCurrentUser) ...[
                  const SizedBox(height: 2),
                  Text('You', style: AppTextStyles.labelSmall.copyWith(color: AppColors.onSurfaceMuted)),
                ]
              ],
            ),
          ),
          if (isCreator)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text('CREATOR', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 1.0)),
            ),
        ],
      ),
    );
  }
}
