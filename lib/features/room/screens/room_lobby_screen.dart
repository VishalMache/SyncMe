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
import '../../../core/router/app_router.dart';
import '../../../core/trip/trip_cubit.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';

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
  }

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Trip code copied!')),
    );
  }

  void _shareRoom(String code) {
    final link = 'com.syncme.app://join/room/$code';
    Share.share(
      'Join my live SyncMe trip!\n\nRoom Code: $code\nLink: $link',
      subject: 'SyncMe trip invite',
    );
  }

  Future<bool> _confirm(String title, String text, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(yes, style: const TextStyle(color: AppColors.error)),
            ),
          ],
        ),
      ) ??
      false;

  void _openHistory(RoomModel room) => context.openFromHome(
      '/room/${room.id}/history?roomName=${Uri.encodeComponent(room.name)}');

  Future<void> _onLeft() async {
    final trip = context.read<TripCubit>();
    if (trip.state.isSharing(widget.roomId)) await trip.stop();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('You left the trip')));
    context.canPop() ? context.pop() : context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<RoomBloc, RoomState>(
      listener: (context, state) {
        if (state is RoomEnded) {
          // The map may be open above this screen and does this itself.
          if (ModalRoute.of(context)?.isCurrent == true) {
            _openHistory(state.room);
          }
        } else if (state is RoomLeftState) {
          _onLeft();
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
        buildWhen: (_, state) => state is! RoomLeftState,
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
              onJoin: () => _roomBloc.add(RoomJoinRequested(state.room.id)),
              onHistory: () => _openHistory(state.room),
              onEnd: () async {
                if (await _confirm('End trip',
                    'End this trip for all members? Nobody can restart it.', 'End trip')) {
                  _roomBloc.add(RoomEndRequested(state.room.id));
                }
              },
              onLeave: () async {
                if (await _confirm('Leave trip',
                    'Your group will no longer see your location.', 'Leave')) {
                  _roomBloc.add(RoomLeaveRequested(state.room.id));
                }
              },
            );
          }
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: FilledButton(
                onPressed: () => state is RoomEnded
                    ? _openHistory(state.room)
                    : _roomBloc.add(RoomLoadRequested(widget.roomId)),
                child: Text(state is RoomEnded
                    ? 'This trip has ended. See the route'
                    : 'Open trip'),
              ),
            ),
          );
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
  final VoidCallback onJoin;
  final VoidCallback onHistory;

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
    required this.onJoin,
    required this.onHistory,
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
    final isMember = members.any((m) => m.userId == currentUid);
    final isEnded = room.status == RoomStatus.ended;
    final isActive = room.status == RoomStatus.active && isMember;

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
          onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
        ),
        actions: [
          if (!isCreator && isMember && !isEnded)
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                child: const Icon(Icons.exit_to_app_rounded, color: Colors.white, size: 18),
              ),
              onPressed: onLeave,
              tooltip: 'Leave trip',
            ),
          if (isCreator && room.status != 'ended')
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                child: const Icon(Icons.stop_circle_outlined, color: Colors.white, size: 18),
              ),
              onPressed: onEnd,
              tooltip: 'End trip',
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
              if (isEnded || !isMember)
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                    onPressed: isEnded ? onHistory : onJoin,
                    child: Text(isEnded ? 'See the route' : 'Join trip'),
                  ),
                )
              else if (room.status == RoomStatus.pending && !isCreator)
                Text('The trip starts when the creator starts it.',
                    style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted)),
              if (isActive)
                GestureDetector(
                  onTap: () => context.push('/room/${room.id}/map'),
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
          Text('TRIP CODE', style: AppTextStyles.labelSmall.copyWith(color: AppColors.onSurfaceMuted, fontWeight: FontWeight.w900, letterSpacing: 2.0)),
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
                    (member.displayName?.trim().isNotEmpty == true ? member.displayName!.trim() : 'M').characters.first.toUpperCase(),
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
                  (member.displayName == null || member.displayName!.isEmpty || member.displayName == 'Unknown') ? 'Member' : member.displayName!,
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
