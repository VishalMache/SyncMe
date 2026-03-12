import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../bloc/group_bloc.dart';
import '../model/group_model.dart';

class GroupDashboardScreen extends StatefulWidget {
  final String groupId;
  const GroupDashboardScreen({super.key, required this.groupId});

  @override
  State<GroupDashboardScreen> createState() => _GroupDashboardScreenState();
}

class _GroupDashboardScreenState extends State<GroupDashboardScreen> {
  @override
  void initState() {
    super.initState();
    context.read<GroupBloc>().add(GroupLoadRequested(widget.groupId));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<GroupBloc, GroupState>(
      builder: (context, state) {
        if (state is GroupLoading || state is GroupInitial) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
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

        if (state is GroupLoaded) {
          return _GroupDashboard(
            group: state.group,
            memberCount: state.members.length,
          );
        }

        return const Scaffold(body: SizedBox.shrink());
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
            onPressed: () =>
                context.push('/group/${group.id}/members'),
            tooltip: 'Members',
          ),
          IconButton(
            icon: const Icon(Icons.share_rounded),
            onPressed: () =>
                context.push('/group/${group.id}/invite'),
            tooltip: 'Invite',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          context
              .read<GroupBloc>()
              .add(GroupLoadRequested(group.id));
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
                    onTap: () => context.push(
                      '/room/create?groupId=${group.id}',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ActionCard(
                    icon: Icons.person_add_rounded,
                    label: 'Invite',
                    color: const Color(0xFF5D8AA8),
                    onTap: () =>
                        context.push('/group/${group.id}/invite'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Rooms section placeholder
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
            Container(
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