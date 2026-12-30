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
      'Join my live SyncMe trip!\n\nTrip Code: $code\nLink: $link',
      subject: 'SyncMe trip invite',
    );
  }

  Future<bool> _confirm(String title, String text, String yes) async =>
      await showLakeSheet<bool>(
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
              child: Text(yes),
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
  const _LobbyPage({required this.body});

  @override
  Widget build(BuildContext context) {
    return LakePage(
      title: 'Trip lobby',
      showBack: false,
      trailing: Row(
        children: [
          LakeRoundButton(
            icon: LucideIcons.arrowLeft,
            label: 'Back',
            onTap: () => context.canPop() ? context.pop() : context.go('/home'),
          ),
        ],
      ),
      body: body,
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

  @override
  Widget build(BuildContext context) {
    final isMember = members.any((m) => m.userId == currentUid);
    final isEnded = room.status == RoomStatus.ended;
    final isActive = room.status == RoomStatus.active && isMember;
    final muted =
        AppTextStyles.bodyLarge.copyWith(color: AppColors.onSurfaceMuted);
    final red = TextButton.styleFrom(
        foregroundColor: AppColors.error,
        minimumSize: const Size.fromHeight(48));

    return _LobbyPage(
      body: RefreshIndicator(
        onRefresh: () async =>
            context.read<RoomBloc>().add(RoomLoadRequested(room.id)),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(room.name,
                style: AppTextStyles.displayLarge,
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            if (room.description != null && room.description!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(room.description!,
                  style: muted, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 12),
            LakeLabel(isEnded
                ? 'Ended'
                : room.status == RoomStatus.active
                    ? 'Live'
                    : 'Not started'),
            const SizedBox(height: 4),
            if (room.roomCode != null) ...[
              _buildCodeCard(),
              const SizedBox(height: 16),
            ],
            if (isCreator && room.status == 'pending')
              ElevatedButton.icon(
                onPressed: onStart,
                icon: const Icon(LucideIcons.play, size: 20),
                label: const Text('Start Live Tracking'),
              ),
            if (isEnded || !isMember)
              ElevatedButton(
                onPressed: isEnded ? onHistory : onJoin,
                child: Text(isEnded ? 'See the route' : 'Join trip'),
              )
            else if (room.status == RoomStatus.pending && !isCreator)
              Text('The trip starts when the creator starts it.', style: muted),
            if (isActive)
              ElevatedButton.icon(
                onPressed: () => context.push('/room/${room.id}/map'),
                icon: const Icon(LucideIcons.map, size: 20),
                label: const Text('Open Live Map'),
              ),
            const SizedBox(height: 24),
            LakeLabel('Members (${members.length})'),
            if (members.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('Waiting for members to join...', style: muted),
              )
            else
              ...members.map((m) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _MemberTile(
                      member: m,
                      isCurrentUser: m.userId == currentUid,
                      isCreator: m.userId == room.createdBy,
                    ),
                  )),
            const SizedBox(height: 8),
            if (!isCreator && isMember && !isEnded)
              TextButton(
                  onPressed: onLeave,
                  style: red,
                  child: const Text('Leave trip')),
            if (isCreator && room.status != 'ended')
              TextButton(
                  onPressed: onEnd, style: red, child: const Text('End trip')),
          ],
        ),
      ),
    );
  }

  Widget _buildCodeCard() {
    final plain = TextButton.styleFrom(foregroundColor: AppColors.onSurface);
    return LakeCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LakeLabel('Trip code'),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(room.roomCode!,
                      style: AppTextStyles.displayMedium),
                ),
              ),
              TextButton(
                onPressed: () => onCopyCode(room.roomCode!),
                style: plain,
                child: const Text('Copy'),
              ),
              TextButton(
                onPressed: () => onShareCode(room.roomCode!),
                style: plain,
                child: const Text('Share'),
              ),
            ],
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
    return LakeRow(
      leading: LakeAvatar(url: member.avatarUrl, id: member.userId, size: 48),
      title: (member.displayName == null ||
              member.displayName!.isEmpty ||
              member.displayName == 'Unknown')
          ? 'Member'
          : member.displayName!,
      subtitle: [isCreator ? 'Creator' : 'Member', if (isCurrentUser) 'You']
          .join(' · '),
    );
  }
}
