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
import '../../features/settings/screens/settings_screen.dart';
import '../../features/auth/bloc/auth_bloc.dart';
import '../services/hive_service.dart';
import '../../features/profile/bloc/profile_bloc.dart';
import '../../features/room/model/room_model.dart';

class AppRouter {
  // Routes that do NOT require authentication
  static const _publicRoutes = [
    '/splash',
    '/onboarding',
    '/login',
    '/login-callback', // OAuth deep-link — handled by Supabase internally
  ];

  static GoRouter createRouter(AuthBloc authBloc) {
    return GoRouter(
      initialLocation: '/splash',
      // Rebuild router when AuthBloc state changes
      refreshListenable: GoRouterAuthNotifier(authBloc),
      redirect: (context, state) {
        // Handle Supabase custom scheme deep link (com.syncup.app://login-callback/)
        // GoRouter sees the host as 'login-callback' and the path as '/' by default.
        if (state.uri.scheme == 'com.syncup.app' &&
            state.uri.host == 'login-callback') {
          return '/login-callback';
        }

        final authState = authBloc.state;
        final isPublic = _publicRoutes.contains(state.matchedLocation);

        // Still loading — don't redirect; let the current screen show its spinner.
        // Redirecting to /splash here was causing the post-OAuth callback to
        // get trapped: the router evaluated while AuthLoading was still set.
        if (authState is AuthLoading || authState is AuthInitial) {
          return null;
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
        // Catches com.syncup.app://login-callback/... after Google OAuth.
        // Supabase's internal app_links listener processes the token;
        // once AuthAuthenticated fires the router navigates to /home.
        GoRoute(
          path: '/login-callback',
          name: 'login-callback',
          builder: (context, state) => const Scaffold(
            backgroundColor: Color(0xFFE0F2F1),
            body: Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF8A65)),
              ),
            ),
          ),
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
        // Generic entry point: smartly routes to lobby (handles pending/active/ended)
        GoRoute(
          path: '/room/:roomId',
          name: 'room',
          builder: (context, state) {
            final roomId = state.pathParameters['roomId']!;
            return RoomLobbyScreen(roomId: roomId);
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
            final room = state.extra as RoomModel;
            return RoomMapScreen(roomId: roomId, room: room);
          },
        ),
        GoRoute(
          path: '/room/:roomId/history',
          name: 'room-history',
          builder: (context, state) {
            final roomId = state.pathParameters['roomId']!;
            final roomName = state.uri.queryParameters['roomName'] ?? 'Room History';
            return RoomHistoryScreen(roomId: roomId, roomName: roomName);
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

        // ── Settings ─────────────────────────────────────────────────────
        GoRoute(
          path: '/settings',
          name: 'settings',
          builder: (context, state) => const SettingsScreen(),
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