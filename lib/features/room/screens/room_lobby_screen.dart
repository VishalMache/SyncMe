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
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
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
      backgroundColor: const Color(0xFFE0F2F1),
      appBar: AppBar(
        title: Text(room.name),
        backgroundColor: const Color(0xFF2C3E50),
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
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(room.name,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF2C3E50),
                              )),
                            if (room.description != null)
                              Text(room.description!,
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 13,
                                  color: Color(0xFF7F8C8D),
                                )),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _statusColor.withAlpha(30),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          room.status.toUpperCase(),
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _statusColor,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (room.roomCode != null) ...[
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 16),
                    const Text('ROOM CODE',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF7F8C8D),
                        letterSpacing: 2.0,
                      )),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GestureDetector(
                          onTap: () => onCopyCode(room.roomCode!),
                          child: Text(
                            room.roomCode!,
                            style: const TextStyle(
                              fontFamily: 'Courier New',
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFFF8A65),
                              letterSpacing: 8.0,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        IconButton(
                          onPressed: () => onShareCode(room.roomCode!),
                          icon: const Icon(Icons.share_rounded, color: Color(0xFF7F8C8D)),
                          tooltip: 'Share Room',
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('Tap code to copy or use share icon',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        color: Color(0xFF7F8C8D),
                      )),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Text('MEMBERS',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF7F8C8D),
                    letterSpacing: 1.2,
                  )),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF8A65).withAlpha(30),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('${members.length}',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFFF8A65),
                    )),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (members.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Text('Waiting for members to join...',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      color: Color(0xFF7F8C8D),
                    )),
                ),
              )
            else
              ...members.map((m) => _MemberTile(
                member: m,
                isCurrentUser: m.userId == currentUid,
                isCreator: m.userId == room.createdBy,
              )),
            const SizedBox(height: 32),
            if (isCreator && room.status == 'pending')
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: onStart,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF27AE60),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 28),
                  label: const Text('Start Room',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    )),
                ),
              ),
            if (room.status == 'active')
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF27AE60).withAlpha(20),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF27AE60).withAlpha(80)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.circle, color: Color(0xFF27AE60), size: 12),
                    SizedBox(width: 8),
                    Text('Room is LIVE',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF27AE60),
                      )),
                  ],
                ),
              ),
            if (room.status == 'active')
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () => context.push('/room/${room.id}/map', extra: room),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2C3E50),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.map_rounded),
                    label: const Text(
                      'Open Live Map',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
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
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: isCurrentUser
            ? Border.all(color: const Color(0xFFFF8A65).withAlpha(80))
            : null,
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: const Color(0xFFFF8A65),
            backgroundImage: member.avatarUrl != null
                ? NetworkImage(member.avatarUrl!) : null,
            child: member.avatarUrl == null
                ? Text(
                    (member.displayName ?? 'U')[0].toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFF2C3E50),
              ),
            ),
          ),
          if (isCreator)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFFF8A65).withAlpha(30),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text('Creator',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFFF8A65),
                )),
            ),
        ],
      ),
    );
  }
}
