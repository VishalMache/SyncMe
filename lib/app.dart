import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/repository/auth_repository.dart';
import 'features/group/bloc/group_bloc.dart';
import 'features/group/repository/group_repository.dart';
import 'features/profile/bloc/profile_bloc.dart';
import 'features/room/bloc/room_bloc.dart';
import 'features/room/repository/room_repository.dart';
import 'features/room/repository/pin_repository.dart';
import 'features/room/repository/route_repository.dart';
import 'core/services/connectivity_service.dart';
import 'core/services/location_service.dart';
import 'core/services/network_quality_service.dart';
import 'core/services/nearby_service.dart';
import 'core/widgets/offline_banner.dart';
import 'features/location/bloc/location_bloc.dart';
import 'features/room/bloc/map_bloc.dart';
import 'features/sos/bloc/sos_bloc.dart';
import 'features/chat/bloc/chat_bloc.dart';
import 'features/chat/repository/chat_repository.dart';
import 'core/services/deep_link_service.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

class SyncMeApp extends StatefulWidget {
  const SyncMeApp({super.key});

  @override
  State<SyncMeApp> createState() => _SyncMeAppState();
}

class _SyncMeAppState extends State<SyncMeApp> {
  late final AuthRepository _authRepository;
  late final GroupRepository _groupRepository;
  late final RoomRepository _roomRepository;
  late final PinRepository _pinRepository;
  late final RouteRepository _routeRepository;
  late final ChatRepository _chatRepository;
  late final ConnectivityService _connectivityService;
  late final NetworkQualityService _networkQualityService;
  late final NearbyService _nearbyService;
  late final LocationService _locationService;
  late final AuthBloc _authBloc;
  late final ProfileBloc _profileBloc;
  late final GroupBloc _groupBloc;
  late final RoomBloc _roomBloc;
  late final ChatBloc _chatBloc;
  late final LocationBloc _locationBloc;
  late final MapBloc _mapBloc;
  late final SosBloc _sosBloc;
  late final GoRouter _router;
  StreamSubscription<AuthState>? _authSubscription;
  DeepLinkService? _deepLinkService;
  bool _deepLinkInitialized = false;

  @override
  void initState() {
    super.initState();
    _authRepository = AuthRepository();
    _groupRepository = GroupRepository();
    _roomRepository = RoomRepository();
    _pinRepository = PinRepository();
    _routeRepository = RouteRepository();
    _chatRepository = ChatRepository();
    _connectivityService = ConnectivityService();
    _networkQualityService = NetworkQualityService(
      connectivityService: _connectivityService,
    );
    _nearbyService = NearbyService();
    _locationService = LocationService(
      connectivityService: _connectivityService,
      routeRepository: _routeRepository,
      nearbyService: _nearbyService,
    );

    _authBloc = AuthBloc(authRepository: _authRepository)
      ..add(const AuthStarted());

    // Init blocs but do NOT load data yet — wait for auth to be confirmed.
    _profileBloc = ProfileBloc(authRepository: _authRepository);
    _groupBloc = GroupBloc(groupRepository: _groupRepository);
    _roomBloc = RoomBloc(roomRepository: _roomRepository);
    _chatBloc = ChatBloc(
      chatRepository: _chatRepository,
      connectivityService: _connectivityService,
    );
    _locationBloc = LocationBloc(locationService: _locationService);
    _mapBloc = MapBloc(
      locationService: _locationService,
      pinRepository: _pinRepository,
    );
    _sosBloc = SosBloc(locationService: _locationService);
    _router = AppRouter.createRouter(_authBloc);

    // Load profile + groups only AFTER the user is authenticated.
    _authSubscription = _authBloc.stream.listen((state) {
      if (state is AuthAuthenticated) {
        _profileBloc.add(const ProfileLoadRequested());
        _groupBloc.add(const GroupsLoadRequested());
        debugPrint('✅ APP: profile + groups load triggered after auth');

        if (!_deepLinkInitialized) {
          _deepLinkInitialized = true;
          _deepLinkService = DeepLinkService(
            router: _router,
            groupBloc: _groupBloc,
            roomBloc: _roomBloc,
          );
          _deepLinkService?.init();
        }

        // Auto-restore tracking if app was killed while tracking was active
        _tryRestoreTracking();
      }
    });
  }

  /// If the app was killed while tracking was active, resume tracking.
  Future<void> _tryRestoreTracking() async {
    // Don't restore if already tracking
    if (_locationService.isTracking) return;

    final persisted = _locationService.getPersistedActiveRoom();
    if (persisted == null) return;

    final roomId = persisted['room_id'] as String;
    final displayName = persisted['display_name'] as String?;
    final avatarUrl = persisted['avatar_url'] as String?;

    debugPrint('🔄 APP: restoring tracking for room $roomId');

    _locationBloc.add(LocationTrackingStarted(
      roomId,
      displayName: displayName,
      avatarUrl: avatarUrl,
    ));
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _authBloc.close();
    _profileBloc.close();
    _groupBloc.close();
    _roomBloc.close();
    _chatBloc.close();
    _locationBloc.close();
    _mapBloc.close();
    _sosBloc.close();
    _networkQualityService.dispose();
    _nearbyService.dispose();
    _connectivityService.dispose();
    _deepLinkService?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<ConnectivityService>.value(
          value: _connectivityService,
        ),
        RepositoryProvider<NetworkQualityService>.value(
          value: _networkQualityService,
        ),
        RepositoryProvider<NearbyService>.value(
          value: _nearbyService,
        ),
        RepositoryProvider<LocationService>.value(
          value: _locationService,
        ),
        RepositoryProvider<PinRepository>.value(
          value: _pinRepository,
        ),
        RepositoryProvider<RouteRepository>.value(
          value: _routeRepository,
        ),
        RepositoryProvider<RoomRepository>.value(
          value: _roomRepository,
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: _authBloc),
        BlocProvider<ProfileBloc>.value(value: _profileBloc),
        BlocProvider<GroupBloc>.value(value: _groupBloc),
        BlocProvider<RoomBloc>.value(value: _roomBloc),
        BlocProvider<ChatBloc>.value(value: _chatBloc),
        BlocProvider<LocationBloc>.value(value: _locationBloc),
        BlocProvider<MapBloc>.value(value: _mapBloc),
        BlocProvider<SosBloc>.value(value: _sosBloc),
      ],
      child: WithForegroundTask(
        child: MaterialApp.router(
          title: 'SyncMe',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          routerConfig: _router,
          builder: (context, child) {
            return OfflineBanner(
              connectivityService: _connectivityService,
              child: child!,
            );
          },
        ),
      ),
      ),
    );
  }
}