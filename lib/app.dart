import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:go_router/go_router.dart';
import 'core/constants/supabase_constants.dart';
import 'core/router/app_router.dart';
import 'core/services/connectivity_service.dart';
import 'core/services/deep_link_service.dart';
import 'core/services/fcm_service.dart';
import 'core/services/hive_service.dart';
import 'core/services/nearby_service.dart';
import 'core/services/room_channel_service.dart';
import 'core/theme/app_theme.dart';
import 'core/trip/trip_api.dart';
import 'core/trip/trip_cubit.dart';
import 'core/trip/trip_engine.dart';
import 'core/trip/trip_store.dart';
import 'core/widgets/offline_banner.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/repository/auth_repository.dart';
import 'features/chat/bloc/chat_bloc.dart';
import 'features/chat/repository/chat_repository.dart';
import 'features/group/bloc/group_bloc.dart';
import 'features/group/repository/group_repository.dart';
import 'features/profile/bloc/profile_bloc.dart';
import 'features/room/bloc/room_bloc.dart';
import 'features/room/repository/pin_repository.dart';
import 'features/room/repository/room_repository.dart';
import 'features/room/repository/route_repository.dart';
import 'features/sos/bloc/sos_bloc.dart';

class SyncMeApp extends StatefulWidget {
  const SyncMeApp({super.key});

  @override
  State<SyncMeApp> createState() => _SyncMeAppState();
}

class _SyncMeAppState extends State<SyncMeApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _connectivity = ConnectivityService();
  final _nearby = NearbyService();
  final _channels = RoomChannelService();
  final _pins = PinRepository();
  final _routes = RouteRepository();
  final _rooms = RoomRepository();
  final _tripStore = TripStore();

  late final TripCubit _trip;
  late final SosBloc _sos;
  late final FcmService _push;
  late final AuthBloc _auth;
  late final ProfileBloc _profile;
  late final GroupBloc _groups;
  late final RoomBloc _roomLists;
  late final ChatBloc _chat;
  late final GoRouter _router;
  late final DeepLinkService _links;
  final List<StreamSubscription> _subs = [];
  String? _userId;

  @override
  void initState() {
    super.initState();
    final api = TripApi(
      url: SupabaseConstants.supabaseUrl,
      anonKey: SupabaseConstants.supabaseAnonKey,
      token: TripCubit.appToken,
    );
    _trip = TripCubit(
      store: _tripStore,
      api: api,
      nearby: _nearby,
      connectivity: _connectivity,
    );
    _sos = SosBloc(
      store: _tripStore,
      sender: SosSender(_tripStore, api),
      wakeTracker: () => FlutterForegroundTask.sendDataToTask('reload'),
    );
    _push = FcmService(onOpen: _openFromPush);
    final authRepository = AuthRepository();
    _auth = AuthBloc(
      authRepository: authRepository,
      beforeSignOut: () async {
        await _trip.stop();
        await _push.unregister();
      },
      afterSignOut: () async {
        await _trip.stop();
        await _tripStore.clearSos();
        await HiveService.clearUserData();
      },
    )..add(const AuthStarted());
    _profile = ProfileBloc(authRepository: authRepository);
    _groups = GroupBloc(groupRepository: GroupRepository());
    _roomLists = RoomBloc(roomRepository: _rooms, channels: _channels);
    _chat = ChatBloc(
      chatRepository: ChatRepository(),
      channels: _channels,
      connectivity: _connectivity,
    );
    _router = AppRouter.createRouter(_auth);
    _links = DeepLinkService(groupBloc: _groups, roomBloc: _roomLists);

    _subs.addAll([
      _auth.stream.listen(_onAuth),
      _trip.stream
          .map((s) => s.notice)
          .distinct()
          .listen((notice) {
        if (notice != null) _tell(notice);
        // An SOS ends together with its trip.
        _sos.add(const SosChecked());
      }),
      _sos.stream.map((s) => s.error).distinct().listen((error) {
        if (error != null) _tell('SOS was not sent: $error');
      }),
      _roomLists.stream.listen((state) {
        if (state is RoomJoined) _openFromHome('/room/${state.room.id}');
        if (state is RoomError) _tell(state.message);
      }),
      _groups.stream.listen((state) {
        if (state is GroupJoined) {
          _openFromHome('/group/${state.group.id}');
        }
        if (state is GroupError) _tell(state.message);
      }),
    ]);
    unawaited(_push.init());
  }

  void _tell(String text) => _messenger.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _onAuth(AuthState state) async {
    if (state is AuthUnauthenticated) {
      _userId = null;
      _profile.add(const ProfileCleared());
      return;
    }
    if (state is! AuthAuthenticated || state.user.id == _userId) return;
    _userId = state.user.id;
    _profile.add(const ProfileLoadRequested());
    _groups.add(const GroupsLoadRequested());
    _chat.add(const ChatFlushRequested());
    await _trip.restore(state.user.id);
    _sos.add(const SosChecked());
    await _links.init();
    await _push.onSignedIn();
  }

  /// Also leaves the splash screen, which would replace the page otherwise.
  void _openFromHome(String path) {
    _router.go('/home');
    _router.push(path);
  }

  void _openFromPush(Map<String, dynamic> data) {
    final roomId = data['room_id'];
    if (roomId == null || _userId == null) return;
    _openFromHome(data['type'] == 'chat'
        ? '/room/$roomId/chat'
        : '/room/$roomId/map');
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _links.dispose();
    _push.dispose();
    _auth.close();
    _profile.close();
    _groups.close();
    _roomLists.close();
    _chat.close();
    _sos.close();
    _trip.close();
    _nearby.dispose();
    _connectivity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: _connectivity),
        RepositoryProvider.value(value: _nearby),
        RepositoryProvider.value(value: _channels),
        RepositoryProvider.value(value: _pins),
        RepositoryProvider.value(value: _routes),
        RepositoryProvider.value(value: _rooms),
        RepositoryProvider.value(value: _push),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _auth),
          BlocProvider.value(value: _profile),
          BlocProvider.value(value: _groups),
          BlocProvider.value(value: _roomLists),
          BlocProvider.value(value: _chat),
          BlocProvider.value(value: _trip),
          BlocProvider.value(value: _sos),
        ],
        child: MaterialApp.router(
          title: 'SyncMe',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _messenger,
          theme: AppTheme.lightTheme,
          routerConfig: _router,
          builder: (context, child) => ListenableBuilder(
            listenable: _router.routerDelegate,
            builder: (context, _) {
              final pages = _router.routerDelegate.currentConfiguration;
              final onMap = pages.isNotEmpty &&
                  pages.last.matchedLocation.endsWith('/map');
              return OfflineBanner(
                connectivityService: _connectivity,
                show: !onMap,
                child: child!,
              );
            },
          ),
        ),
      ),
    );
  }
}
