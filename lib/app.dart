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

class SyncUpApp extends StatefulWidget {
  const SyncUpApp({super.key});

  @override
  State<SyncUpApp> createState() => _SyncUpAppState();
}

class _SyncUpAppState extends State<SyncUpApp> {
  late final AuthRepository _authRepository;
  late final GroupRepository _groupRepository;
  late final AuthBloc _authBloc;
  late final ProfileBloc _profileBloc;
  late final GroupBloc _groupBloc;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _authRepository = AuthRepository();
    _groupRepository = GroupRepository();
    _authBloc = AuthBloc(authRepository: _authRepository)
      ..add(const AuthStarted());
    _profileBloc = ProfileBloc(authRepository: _authRepository)
      ..add(const ProfileLoadRequested());
    _groupBloc = GroupBloc(groupRepository: _groupRepository)
      ..add(const GroupsLoadRequested());
    _router = AppRouter.createRouter(_authBloc);
  }

  @override
  void dispose() {
    _authBloc.close();
    _profileBloc.close();
    _groupBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: _authBloc),
        BlocProvider<ProfileBloc>.value(value: _profileBloc),
        BlocProvider<GroupBloc>.value(value: _groupBloc),
        // RoomBloc — Day 11
      ],
      child: MaterialApp.router(
        title: 'SyncUp',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        routerConfig: _router,
      ),
    );
  }
}