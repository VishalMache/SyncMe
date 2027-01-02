// lib/features/room/screens/room_lobby_screen.dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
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
import '../../../core/widgets/lake.dart';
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
  // True from a tap on Start, Join, End or Leave until the server answers.
  bool _busy = false;

  Future<void> _send(RoomEvent event) async {
    if (!mounted || _roomBloc.isClosed || _busy) return;
    setState(() => _busy = true);
    _roomBloc.add(event);
    try {
      // Any answer ends the wait. The limit is for an answer that changes nothing.
      await _roomBloc.stream.first.timeout(const Duration(seconds: 20));
    } catch (_) {}
    if (mounted) setState(() => _busy = false);
  }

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
      const SnackBar(content: Text('Trip code copied')),
    );
  }

  void _shareRoom(String code) {
    final link = 'com.syncme.app://join/room/$code';
    Share.share(
      'Join my live SyncMe trip!\n\nTrip Code: $code\nLink: $link',
      subject: 'SyncMe trip invite',
    );
  }

  Future<bool> _confirm(String title, String text, String yes) =>
      lakeConfirm(context, title: title, text: text, yes: yes, danger: true);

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
              backgroundColor: AppColors.error,
            ),
          );
        }
      },
      child: BlocBuilder<RoomBloc, RoomState>(
        buildWhen: (_, state) => state is! RoomLeftState,
        builder: (context, state) {
          if (state is RoomLoading || state is RoomInitial) {
            return const _LobbyPage(
              body: Center(
                  child: CircularProgressIndicator(color: AppColors.primary)),
            );
          }
          if (state is RoomError) {
            return _LobbyPage(
              body: LakeState(
                icon: LucideIcons.cloudOff,
                title: state.message,
                action: 'Retry',
                onAction: () => _roomBloc.add(RoomLoadRequested(widget.roomId)),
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
              busy: _busy,
              onStart: () => _send(RoomStartRequested(state.room.id)),
              onJoin: () => _send(RoomJoinRequested(state.room.id)),
              onHistory: () => _openHistory(state.room),
              onEnd: () async {
                if (await _confirm('End trip',
                    'End this trip for all members? Nobody can restart it.', 'End trip')) {
                  _send(RoomEndRequested(state.room.id));
                }
              },
              onLeave: () async {
                if (await _confirm('Leave trip',
                    'Your group will no longer see your location.', 'Leave')) {
                  _send(RoomLeaveRequested(state.room.id));
                }
              },
            );
          }
          return _LobbyPage(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: ElevatedButton(
                  onPressed: () => state is RoomEnded
                      ? _openHistory(state.room)
                      : _roomBloc.add(RoomLoadRequested(widget.roomId)),
                  child: Text(state is RoomEnded
                      ? 'This trip has ended. See the route'
                      : 'Open trip'),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The lobby page frame. Its back button goes home when there is no page
/// to go back to (for example after opening an invite link).
class _LobbyPage extends StatelessWidget {
  final Widget body;
  final Widget? bottom;
  const _LobbyPage({required this.body, this.bottom});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: bottom == null
          ? null
          : LakeBottom(child: bottom!),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 12, 0),
              child: IconButton(
                tooltip: 'Back',
                icon: const Icon(LucideIcons.arrowLeft,
                    color: AppColors.onSurface),
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/home'),
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

class _LobbyBody extends StatelessWidget {
  final RoomModel room;
  final List<RoomMemberModel> members;
  final bool isCreator;
  final bool busy;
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
    required this.busy,
    required this.currentUid,
    required this.onCopyCode,
    required this.onShareCode,
    required this.onStart,
    required this.onEnd,
    required this.onLeave,
    required this.onJoin,
    required this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    final isMember = members.any((m) => m.userId == currentUid);
    final isEnded = room.status == RoomStatus.ended;
    final isLive = room.status == RoomStatus.active;
    final isPending = room.status == RoomStatus.pending;
    final muted =
        AppTextStyles.bodyLarge.copyWith(color: AppColors.onSurfaceMuted);
    final red = TextButton.styleFrom(
        foregroundColor: AppColors.error,
        padding: EdgeInsets.zero,
        minimumSize: const Size(48, 48));

    // The first action is the main one; any other one is dark.
    final actions = <(String, IconData?, VoidCallback)>[
      if (isCreator && isPending)
        ('Start live tracking', LucideIcons.play, onStart),
      if (isEnded)
        ('See the route', null, onHistory)
      else if (!isMember)
        ('Join trip', null, onJoin)
      else if (isLive)
        (
          'Open live map',
          LucideIcons.map,
          () => context.push('/room/${room.id}/map')
        ),
    ];

    return _LobbyPage(
      bottom: actions.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('The trip starts when the creator starts it.',
                  style: muted),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, (label, icon, onTap)) in actions.indexed) ...[
                  if (i > 0) const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: busy ? null : onTap,
                    style: i > 0 ? LakeButtons.dark : null,
                    icon: busy && i == 0
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.5, color: AppColors.onSurface))
                        : icon == null
                            ? null
                            : Icon(icon, size: 20),
                    label: Text(label),
                  ),
                ],
              ],
            ),
      body: RefreshIndicator(
        onRefresh: () async =>
            context.read<RoomBloc>().add(RoomLoadRequested(room.id)),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            Text(room.name,
                style: AppTextStyles.displayLarge,
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  width: 12, height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isLive
                        ? AppColors.success
                        : isEnded
                            ? AppColors.border
                            : AppColors.background,
                    border: Border.all(
                        width: 2,
                        color:
                            isLive ? AppColors.success : AppColors.border),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  isEnded
                      ? 'Ended'
                      : isLive
                          ? 'Live now'
                          : 'Not started',
                  style: AppTextStyles.labelLarge.copyWith(
                      color: isLive
                          ? AppColors.success
                          : AppColors.onSurfaceMuted),
                ),
              ],
            ),
            if (room.description != null && room.description!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(room.description!,
                  style: AppTextStyles.bodyLarge,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 20),
            if (room.roomCode != null) ...[
              _buildCodeBlock(),
              const SizedBox(height: 28),
            ],
            LakeLabel('People (${members.length})'),
            if (members.isEmpty)
              Text('Nobody has joined yet.', style: muted)
            else
              for (final (i, m) in members.indexed) ...[
                if (i > 0) const Divider(),
                _MemberTile(
                  member: m,
                  isCurrentUser: m.userId == currentUid,
                  isCreator: m.userId == room.createdBy,
                ),
              ],
            const SizedBox(height: 8),
            if (!isCreator && isMember && !isEnded)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                    onPressed: busy ? null : onLeave,
                    style: red,
                    child: const Text('Leave trip')),
              ),
            if (isCreator && !isEnded)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                    onPressed: busy ? null : onEnd,
                    style: red,
                    child: const Text('End trip')),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCodeBlock() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 6, 10),
      decoration: BoxDecoration(
        color: AppColors.row,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Trip code',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.onSurfaceMuted)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child:
                      Text(room.roomCode!, style: AppTextStyles.inviteCode),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => onCopyCode(room.roomCode!),
            tooltip: 'Copy code',
            icon: const Icon(LucideIcons.copy,
                color: AppColors.onSurface, size: 22),
          ),
          IconButton(
            onPressed: () => onShareCode(room.roomCode!),
            tooltip: 'Share code',
            icon: const Icon(LucideIcons.share2,
                color: AppColors.onSurface, size: 22),
          ),
        ],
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
    final name = (member.displayName == null ||
            member.displayName!.isEmpty ||
            member.displayName == 'Unknown')
        ? 'Member'
        : member.displayName!;
    return SizedBox(
      height: 64,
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
          if (isCreator) ...[
            const SizedBox(width: 8),
            Text('Creator',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.onSurfaceMuted)),
          ],
        ],
      ),
    );
  }
}
