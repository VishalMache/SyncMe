// lib/features/home/screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../group/bloc/group_bloc.dart';
import '../../group/model/group_model.dart';
import '../../room/bloc/room_bloc.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    context.read<GroupBloc>().add(const GroupsLoadRequested());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0F2F1),
      appBar: AppBar(
        title: const Text('SyncUp'),
        backgroundColor: const Color(0xFF2C3E50),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.person_rounded),
            onPressed: () async {
              await context.push('/profile');
              if (context.mounted) {
                context.read<GroupBloc>().add(const GroupsLoadRequested());
              }
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.push('/group/create');
          if (context.mounted) {
            context.read<GroupBloc>().add(const GroupsLoadRequested());
          }
        },
        backgroundColor: const Color(0xFFFF8A65),
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text(
          'New Group',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
      body: BlocListener<RoomBloc, RoomState>(
        listener: (context, state) {
          if (state is RoomJoined) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Joined room successfully!')),
            );
            context.push('/room/${state.room.id}/lobby').then((_) {
              if (context.mounted) {
                context.read<GroupBloc>().add(const GroupsLoadRequested());
              }
            });
          } else if (state is RoomError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: const Color(0xFFC0392B),
              ),
            );
          } else if (state is RoomInitial || state is RoomEnded) {
            context.read<GroupBloc>().add(const GroupsLoadRequested());
          }
        },
        child: BlocBuilder<GroupBloc, GroupState>(
          buildWhen: (previous, current) {
            return ModalRoute.of(context)?.isCurrent == true;
          },
          builder: (context, state) {
            if (state is GroupLoading || state is GroupInitial) {
              return const Center(child: CircularProgressIndicator());
            }

            if (state is GroupError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 48, color: Color(0xFF7F8C8D)),
                    const SizedBox(height: 12),
                    Text(state.message,
                        style: const TextStyle(fontFamily: 'Poppins')),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => context
                          .read<GroupBloc>()
                          .add(const GroupsLoadRequested()),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              );
            }

            if (state is GroupsLoaded) {
              if (state.groups.isEmpty) {
                return _EmptyState(
                  onCreateTap: () async {
                    await context.push('/group/create');
                    if (context.mounted) {
                      context.read<GroupBloc>().add(const GroupsLoadRequested());
                    }
                  },
                );
              }

              return RefreshIndicator(
                onRefresh: () async => context
                    .read<GroupBloc>()
                    .add(const GroupsLoadRequested()),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                  itemCount: state.groups.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final group = state.groups[index];
                    return _GroupTile(group: group);
                  },
                ),
              );
            }

            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final VoidCallback onCreateTap;
  const _EmptyState({required this.onCreateTap});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.group_outlined,
                size: 72, color: Color(0xFFDDDDDD)),
            const SizedBox(height: 16),
            const Text(
              'No groups yet',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xFF2C3E50),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Create a group to start planning\nyour next adventure.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: Color(0xFF7F8C8D),
                height: 1.6,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onCreateTap,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create Group'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Group tile ────────────────────────────────────────────────────────────────

class _GroupTile extends StatelessWidget {
  final GroupModel group;
  const _GroupTile({required this.group});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        await context.push('/group/${group.id}');
        if (context.mounted) {
          context.read<GroupBloc>().add(const GroupsLoadRequested());
        }
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: const Color(0xFFFF8A65),
              backgroundImage: group.avatarUrl != null
                  ? NetworkImage(group.avatarUrl!)
                  : null,
              child: group.avatarUrl == null
                  ? const Icon(Icons.group_rounded,
                      color: Colors.white, size: 24)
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
                      fontSize: 16,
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: Color(0xFF7F8C8D)),
          ],
        ),
      ),
    );
  }
}
