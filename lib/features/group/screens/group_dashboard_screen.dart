// lib/features/group/screens/group_dashboard_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../bloc/group_bloc.dart';
import '../model/group_model.dart';
import '../model/member_model.dart';
import '../../room/bloc/room_bloc.dart';

class GroupDashboardScreen extends StatefulWidget {
  final String groupId;
  const GroupDashboardScreen({super.key, required this.groupId});

  @override
  State<GroupDashboardScreen> createState() => _GroupDashboardScreenState();
}

class _GroupDashboardScreenState extends State<GroupDashboardScreen> {
  GroupModel? _cachedGroup;
  List<MemberModel>? _cachedMembers;

  @override
  void initState() {
    super.initState();
    context.read<GroupBloc>().add(GroupLoadRequested(widget.groupId));
    context.read<RoomBloc>().add(GroupRoomsLoadRequested(widget.groupId));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<GroupBloc, GroupState>(
      builder: (context, state) {
        // Cache the latest valid data for this specific group
        if (state is GroupLoaded && state.group.id == widget.groupId) {
          _cachedGroup = state.group;
          _cachedMembers = state.members;
        }

        // Always show the screen if we have cached data to prevent blanking and infinite loaders
        if (_cachedGroup != null && _cachedMembers != null) {
          return _GroupDashboard(
            group: _cachedGroup!,
            memberCount: _cachedMembers!.length,
          );
        }

        if (state is GroupError) {
          return Scaffold(
            appBar: AppBar(
              backgroundColor: const Color(0xFF2C3E50),
              foregroundColor: Colors.white,
            ),
            body: Center(child: Text(state.message)),
          );
        }

        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      },
    );
  }
}

class _GroupDashboard extends StatelessWidget {
  final GroupModel group;
  final int memberCount;

  const _GroupDashboard({
    required this.group,
    required this.memberCount,
  });

  Widget _emptyRoomsCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Center(
        child: Text(
          'No active rooms.\nTap "Create Room" to start a trek session.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            color: Color(0xFF7F8C8D),
            height: 1.6,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0F2F1),
      appBar: AppBar(
        title: Text(group.name),
        backgroundColor: const Color(0xFF2C3E50),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.people_rounded),
            onPressed: () async {
              await context.push('/group/${group.id}/members');
              if (context.mounted) {
                context.read<GroupBloc>().add(GroupLoadRequested(group.id));
              }
            },
            tooltip: 'Members',
          ),
          IconButton(
            icon: const Icon(Icons.share_rounded),
            onPressed: () async {
              await context.push('/group/${group.id}/invite');
              if (context.mounted) {
                context.read<GroupBloc>().add(GroupLoadRequested(group.id));
              }
            },
            tooltip: 'Invite',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          context.read<GroupBloc>().add(GroupLoadRequested(group.id));
          context.read<RoomBloc>().add(GroupRoomsLoadRequested(group.id));
        },
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Group header card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: const Color(0xFFFF8A65),
                    backgroundImage: group.avatarUrl != null
                        ? NetworkImage(group.avatarUrl!)
                        : null,
                    child: group.avatarUrl == null
                        ? const Icon(
                            Icons.group_rounded,
                            color: Colors.white,
                            size: 32,
                          )
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group.name,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2C3E50),
                          ),
                        ),
                        if (group.description != null)
                          Text(
                            group.description!,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              color: Color(0xFF7F8C8D),
                            ),
                          ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.people_outline_rounded,
                              size: 14,
                              color: Color(0xFFFF8A65),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$memberCount / ${group.maxMembers} members',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                color: Color(0xFFFF8A65),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Quick actions
            Row(
              children: [
                Expanded(
                  child: _ActionCard(
                    icon: Icons.add_rounded,
                    label: 'Create Room',
                    color: const Color(0xFFFF8A65),
                    onTap: () async {
                      await context.push('/room/create?groupId=${group.id}');
                      if (context.mounted) {
                        context.read<RoomBloc>().add(GroupRoomsLoadRequested(group.id));
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ActionCard(
                    icon: Icons.person_add_rounded,
                    label: 'Invite',
                    color: const Color(0xFF5D8AA8),
                    onTap: () async {
                      await context.push('/group/${group.id}/invite');
                      if (context.mounted) {
                        context.read<GroupBloc>().add(GroupLoadRequested(group.id));
                      }
                    },
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Rooms section
            const Text(
              'ROOMS',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF7F8C8D),
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 12),
            BlocBuilder<RoomBloc, RoomState>(
              buildWhen: (previous, current) {
                // Ignore these states to prevent the background screen from fighting RoomLobbyScreen
                return current is GroupRoomsLoaded;
              },
              builder: (context, roomState) {
                if (roomState is! GroupRoomsLoaded) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
                      context.read<RoomBloc>().add(GroupRoomsLoadRequested(group.id));
                    }
                  });
                  return _emptyRoomsCard();
                }

                final rooms = roomState.rooms
                    .where((r) => r.groupId == group.id)
                    .toList();

                if (rooms.isEmpty) return _emptyRoomsCard();
                
                return Column(
                  children: rooms.map((room) {
                    final isActive = room.status == 'active';
                    return GestureDetector(
                      onTap: () async {
                        await context.push('/room/${room.id}/lobby');
                        if (context.mounted) {
                          context.read<RoomBloc>().add(
                              GroupRoomsLoadRequested(group.id));
                        }
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: isActive
                              ? Border.all(
                                  color: const Color(0xFF27AE60)
                                      .withAlpha(80))
                              : null,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isActive
                                    ? const Color(0xFF27AE60)
                                    : const Color(0xFFFF8A65),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(room.name,
                                      style: const TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF2C3E50),
                                      )),
                                  if (room.roomCode != null)
                                    Text('Code: ${room.roomCode}',
                                        style: const TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 12,
                                          color: Color(0xFF7F8C8D),
                                        )),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: (isActive
                                        ? const Color(0xFF27AE60)
                                        : const Color(0xFFFF8A65))
                                    .withAlpha(30),
                                borderRadius:
                                    BorderRadius.circular(999),
                              ),
                              child: Text(
                                room.status.toUpperCase(),
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isActive
                                      ? const Color(0xFF27AE60)
                                      : const Color(0xFFFF8A65),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.chevron_right_rounded,
                                color: Color(0xFF7F8C8D)),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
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
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withAlpha(25),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withAlpha(60)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
