import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../features/onboarding/screens/splash_screen.dart';
import '../../features/onboarding/screens/onboarding_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/profile_setup_screen.dart';
import '../../features/home/screens/home_screen.dart';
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
          builder: (context, state) => const HomeScreen(),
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