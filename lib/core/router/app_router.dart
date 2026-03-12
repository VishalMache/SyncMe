import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../features/onboarding/screens/splash_screen.dart';
import '../../features/onboarding/screens/onboarding_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/profile_setup_screen.dart';
import '../../features/group/bloc/group_bloc.dart';
import '../../features/group/screens/group_dashboard_screen.dart';
import '../../features/group/screens/create_group_screen.dart';
import '../../features/group/screens/manage_members_screen.dart';
import '../../features/group/screens/invite_screen.dart';
import '../../features/room/screens/create_room_screen.dart';
import '../../features/room/screens/room_lobby_screen.dart';
import '../../features/room/screens/room_map_screen.dart';
import '../../features/room/screens/room_history_screen.dart';
import '../../features/chat/screens/chat_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/auth/bloc/auth_bloc.dart';
import '../services/hive_service.dart';
import '../../features/profile/bloc/profile_bloc.dart';

class AppRouter {
  // Routes that do NOT require authentication
  static const _publicRoutes = [
    '/splash',
    '/onboarding',
    '/login',
  ];

  static GoRouter createRouter(AuthBloc authBloc) {
    return GoRouter(
      initialLocation: '/splash',
      // Rebuild router when AuthBloc state changes
      refreshListenable: GoRouterAuthNotifier(authBloc),
      redirect: (context, state) {
        final authState = authBloc.state;
        final isPublic = _publicRoutes.contains(state.matchedLocation);

        // Still loading
        if (authState is AuthLoading || authState is AuthInitial) {
          // If they are already on a public route like /login, let them stay so they see the loading spinner
          if (isPublic) return null;
          return '/splash';
        }

        // Not authenticated — send to onboarding or login
        if (authState is AuthUnauthenticated || authState is AuthError) {
          if (isPublic) return null;
          return HiveService.isOnboardingComplete ? '/login' : '/onboarding';
        }

        // Authenticated — don't let them sit on auth screens
        if (authState is AuthAuthenticated) {
          if (isPublic) return '/home';
        }

        return null; // No redirect needed
      },
      routes: [
        // ── Onboarding ──────────────────────────────────────────────────
        GoRoute(
          path: '/splash',
          name: 'splash',
          builder: (context, state) => const SplashScreen(),
        ),
        GoRoute(
          path: '/onboarding',
          name: 'onboarding',
          builder: (context, state) => const OnboardingScreen(),
        ),

        // ── Auth ─────────────────────────────────────────────────────────
        GoRoute(
          path: '/login',
          name: 'login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/profile-setup',
          name: 'profile-setup',
          builder: (context, state) => const ProfileSetupScreen(),
        ),

        // ── Home ─────────────────────────────────────────────────────────
        GoRoute(
          path: '/home',
          name: 'home',
          builder: (context, state) => const _HomeScreenPlaceholder(),
        ),

        // ── Group ────────────────────────────────────────────────────────
        GoRoute(
          path: '/group/create',
          name: 'create-group',
          builder: (context, state) => const CreateGroupScreen(),
        ),
        GoRoute(
          path: '/group/:groupId',
          name: 'group-dashboard',
          builder: (context, state) {
            final groupId = state.pathParameters['groupId']!;
            return GroupDashboardScreen(groupId: groupId);
          },
        ),
        GoRoute(
          path: '/group/:groupId/members',
          name: 'manage-members',
          builder: (context, state) {
            final groupId = state.pathParameters['groupId']!;
            return ManageMembersScreen(groupId: groupId);
          },
        ),
        GoRoute(
          path: '/group/:groupId/invite',
          name: 'invite',
          builder: (context, state) {
            final groupId = state.pathParameters['groupId']!;
            return InviteScreen(groupId: groupId);
          },
        ),

        // ── Room ─────────────────────────────────────────────────────────
        GoRoute(
          path: '/room/create',
          name: 'create-room',
          builder: (context, state) {
            final groupId = state.uri.queryParameters['groupId'] ?? '';
            return CreateRoomScreen(groupId: groupId);
          },
        ),
        GoRoute(
          path: '/room/:roomId/lobby',
          name: 'room-lobby',
          builder: (context, state) {
            final roomId = state.pathParameters['roomId']!;
            return RoomLobbyScreen(roomId: roomId);
          },
        ),
        GoRoute(
          path: '/room/:roomId/map',
          name: 'room-map',
          builder: (context, state) {
            final roomId = state.pathParameters['roomId']!;
            return RoomMapScreen(roomId: roomId);
          },
        ),
        GoRoute(
          path: '/room/:roomId/history',
          name: 'room-history',
          builder: (context, state) {
            final roomId = state.pathParameters['roomId']!;
            return RoomHistoryScreen(roomId: roomId);
          },
        ),
        GoRoute(
          path: '/room/:roomId/chat',
          name: 'chat',
          builder: (context, state) {
            final roomId = state.pathParameters['roomId']!;
            return ChatScreen(roomId: roomId);
          },
        ),

        // ── Profile ──────────────────────────────────────────────────────
        GoRoute(
          path: '/profile',
          name: 'profile',
          builder: (context, state) {
            // Trigger load every time profile screen is opened
            context.read<ProfileBloc>().add(const ProfileLoadRequested());
            return const ProfileScreen();
          },
        ),
        // ── Deep links ───────────────────────────────────────────────────
        GoRoute(
          path: '/join/group/:token',
          name: 'join-group',
          builder: (context, state) {
            final token = state.pathParameters['token']!;
            // GroupBloc handles token join in Day 6
            return GroupDashboardScreen(groupId: token);
          },
        ),
        GoRoute(
          path: '/join/room/:token',
          name: 'join-room',
          builder: (context, state) {
            final token = state.pathParameters['token']!;
            // RoomBloc handles token join in Day 8
            return RoomLobbyScreen(roomId: token);
          },
        ),
      ],
      errorBuilder: (context, state) => Scaffold(
        body: Center(
          child: Text(
            'Route not found: ${state.uri}',
            style: const TextStyle(fontFamily: 'Poppins'),
          ),
        ),
      ),
    );
  }
}

// ── Auth notifier for GoRouter refreshListenable ──────────────────────────────
// Tells GoRouter to re-evaluate redirects whenever AuthBloc state changes

class GoRouterAuthNotifier extends ChangeNotifier {
  GoRouterAuthNotifier(AuthBloc authBloc) {
    authBloc.stream.listen((_) => notifyListeners());
  }
}

// ── Home Screen Placeholder ──────────────────────────────────────────────

class _HomeScreenPlaceholder extends StatefulWidget {
  const _HomeScreenPlaceholder();

  @override
  State<_HomeScreenPlaceholder> createState() => _HomeScreenPlaceholderState();
}

class _HomeScreenPlaceholderState extends State<_HomeScreenPlaceholder> {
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
            onPressed: () => context.push('/profile'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/group/create'),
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
      body: BlocBuilder<GroupBloc, GroupState>(
        builder: (context, state) {
          if (state is GroupLoading || state is GroupInitial) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is GroupError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48,
                      color: Color(0xFF7F8C8D)),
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
                        onPressed: () => context.push('/group/create'),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Create Group'),
                      ),
                    ],
                  ),
                ),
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
                  return GestureDetector(
                    onTap: () => context.push('/group/${group.id}'),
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
                },
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }
}