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
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(room.name),
        backgroundColor: AppColors.secondary,
        foregroundColor: Colors.white,
        actions: [
          if (!isCreator)
            IconButton(
              icon: const Icon(Icons.exit_to_app_rounded),
              onPressed: onLeave,
              tooltip: 'Leave room',
            ),
          if (isCreator && room.status != 'ended')
            IconButton(
              icon: const Icon(Icons.stop_circle_outlined),
              onPressed: onEnd,
              tooltip: 'End room',
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          context.read<RoomBloc>().add(RoomLoadRequested(room.id));
        },
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.spacingL),
          children: [
            AppCard(
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(room.name, style: AppTextStyles.headlineMedium),
                            if (room.description != null) ...[
                              const SizedBox(height: AppSizes.spacingXS),
                              Text(room.description!, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted)),
                            ],
                          ],
                        ),
                      ),
                      AppStatusBadge(status: room.status),
                    ],
                  ),
                  if (room.roomCode != null) ...[
                    const SizedBox(height: AppSizes.spacingL),
                    const Divider(),
                    const SizedBox(height: AppSizes.spacingL),
                    Text('ROOM CODE', style: AppTextStyles.labelMedium.copyWith(color: AppColors.onSurfaceMuted, letterSpacing: 2.0)),
                    const SizedBox(height: AppSizes.spacingS),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GestureDetector(
                          onTap: () => onCopyCode(room.roomCode!),
                          child: Text(
                            room.roomCode!,
                            style: AppTextStyles.displayLarge.copyWith(
                              color: AppColors.accent,
                              letterSpacing: 8.0,
                              fontFamily: 'Courier New',
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSizes.spacingM),
                        IconButton(
                          onPressed: () => onShareCode(room.roomCode!),
                          icon: const Icon(Icons.share_rounded, color: AppColors.onSurfaceMuted),
                          tooltip: 'Share Room',
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSizes.spacingXS),
                    Text('Tap code to copy or use share icon', style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceMuted)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSizes.spacingXL),
            Row(
              children: [
                Text('MEMBERS', style: AppTextStyles.labelLarge.copyWith(color: AppColors.onSurfaceMuted, letterSpacing: 1.2)),
                const SizedBox(width: AppSizes.spacingS),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('${members.length}', style: AppTextStyles.labelMedium.copyWith(color: AppColors.primary)),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.spacingM),
            if (members.isEmpty)
              AppCard(
                child: Center(
                  child: Text('Waiting for members to join...', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted)),
                ),
              )
            else
              ...members.map((m) => _MemberTile(
                member: m,
                isCurrentUser: m.userId == currentUid,
                isCreator: m.userId == room.createdBy,
              )),
            const SizedBox(height: AppSizes.spacingXXL),
            if (isCreator && room.status == 'pending')
              SizedBox(
                width: double.infinity,
                child: AppButton.primary(
                  label: 'Start Room',
                  icon: Icons.play_arrow_rounded,
                  onPressed: onStart,
                ),
              ),
            if (room.status == 'active')
              AppCard(
                padding: const EdgeInsets.all(AppSizes.spacingM),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.circle, color: AppColors.error, size: AppSizes.iconXS),
                    const SizedBox(width: AppSizes.spacingS),
                    Text('Room is LIVE', style: AppTextStyles.labelLarge.copyWith(color: AppColors.error)),
                  ],
                ),
              ),
            if (room.status == 'active')
              Padding(
                padding: const EdgeInsets.only(top: AppSizes.spacingM),
                child: SizedBox(
                  width: double.infinity,
                  child: AppButton.secondary(
                    label: 'Open Live Map',
                    icon: Icons.map_rounded,
                    onPressed: () => context.push('/room/${room.id}/map', extra: room),
                  ),
                ),
              ),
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
      margin: const EdgeInsets.only(bottom: AppSizes.spacingS),
      padding: const EdgeInsets.all(AppSizes.spacingM),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: isCurrentUser
            ? Border.all(color: AppColors.primary.withOpacity(0.5), width: 2)
            : Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: AppSizes.avatarSM,
            backgroundColor: AppColors.primary,
            backgroundImage: member.avatarUrl != null ? NetworkImage(member.avatarUrl!) : null,
            child: member.avatarUrl == null
                ? Text(
                    (member.displayName ?? 'U')[0].toUpperCase(),
                    style: AppTextStyles.headlineSmall.copyWith(color: Colors.white),
                  )
                : null,
          ),
          const SizedBox(width: AppSizes.spacingM),
          Expanded(
            child: Text(
              (member.displayName == null || member.displayName!.isEmpty || member.displayName == 'Unknown') ? 'SyncUp User' : member.displayName!,
              style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
          if (isCreator) const AppRoleBadge(role: 'OWNER'),
        ],
      ),
    );
  }
}
