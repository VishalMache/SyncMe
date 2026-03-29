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
import 'core/services/connectivity_service.dart';
import 'core/services/location_service.dart';
import 'core/widgets/offline_banner.dart';
import 'features/location/bloc/location_bloc.dart';
import 'features/room/bloc/map_bloc.dart';

class SyncUpApp extends StatefulWidget {
  const SyncUpApp({super.key});

  @override
  State<SyncUpApp> createState() => _SyncUpAppState();
}

class _SyncUpAppState extends State<SyncUpApp> {
  late final AuthRepository _authRepository;
  late final GroupRepository _groupRepository;
  late final RoomRepository _roomRepository;
  late final ConnectivityService _connectivityService;
  late final LocationService _locationService;
  late final AuthBloc _authBloc;
  late final ProfileBloc _profileBloc;
  late final GroupBloc _groupBloc;
  late final RoomBloc _roomBloc;
  late final LocationBloc _locationBloc;
  late final MapBloc _mapBloc;
  late final GoRouter _router;
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    _authRepository = AuthRepository();
    _groupRepository = GroupRepository();
    _roomRepository = RoomRepository();
    _connectivityService = ConnectivityService();
    _locationService = LocationService(connectivityService: _connectivityService);

    _authBloc = AuthBloc(authRepository: _authRepository)
      ..add(const AuthStarted());

    // Init blocs but do NOT load data yet — wait for auth to be confirmed.
    _profileBloc = ProfileBloc(authRepository: _authRepository);
    _groupBloc = GroupBloc(groupRepository: _groupRepository);
    _roomBloc = RoomBloc(roomRepository: _roomRepository);
    _locationBloc = LocationBloc(locationService: _locationService);
    _mapBloc = MapBloc(locationService: _locationService);
    _router = AppRouter.createRouter(_authBloc);

    // Load profile + groups only AFTER the user is authenticated.
    _authSubscription = _authBloc.stream.listen((state) {
      if (state is AuthAuthenticated) {
        _profileBloc.add(const ProfileLoadRequested());
        _groupBloc.add(const GroupsLoadRequested());
        debugPrint('✅ APP: profile + groups load triggered after auth');
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _authBloc.close();
    _profileBloc.close();
    _groupBloc.close();
    _roomBloc.close();
    _locationBloc.close();
    _mapBloc.close();
    _connectivityService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<ConnectivityService>.value(
          value: _connectivityService,
        ),
        RepositoryProvider<LocationService>.value(
          value: _locationService,
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: _authBloc),
        BlocProvider<ProfileBloc>.value(value: _profileBloc),
        BlocProvider<GroupBloc>.value(value: _groupBloc),
        BlocProvider<RoomBloc>.value(value: _roomBloc),
        BlocProvider<LocationBloc>.value(value: _locationBloc),
        BlocProvider<MapBloc>.value(value: _mapBloc),
      ],
      child: MaterialApp.router(
        title: 'SyncUp',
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
    );
  }
}