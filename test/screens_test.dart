// Opens the main screens against a pretend server, on a small phone.
import 'dart:convert';
import 'dart:io';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:syncmeup/core/services/connectivity_service.dart';
import 'package:syncmeup/core/services/nearby_service.dart';
import 'package:syncmeup/core/services/room_channel_service.dart';
import 'package:syncmeup/core/theme/app_theme.dart';
import 'package:syncmeup/core/widgets/lake.dart';
import 'package:syncmeup/core/trip/trip_api.dart';
import 'package:syncmeup/core/trip/trip_cubit.dart';
import 'package:syncmeup/core/trip/trip_engine.dart';
import 'package:syncmeup/core/trip/trip_store.dart';
import 'package:syncmeup/features/auth/bloc/auth_bloc.dart' hide AuthState;
import 'package:syncmeup/features/auth/repository/auth_repository.dart';
import 'package:syncmeup/features/auth/screens/login_screen.dart';
import 'package:syncmeup/features/chat/screens/chat_list_screen.dart';
import 'package:syncmeup/features/onboarding/screens/onboarding_screen.dart';
import 'package:syncmeup/features/group/bloc/group_bloc.dart';
import 'package:syncmeup/features/group/repository/group_repository.dart';
import 'package:syncmeup/features/group/screens/group_dashboard_screen.dart';
import 'package:syncmeup/features/group/screens/invite_screen.dart';
import 'package:syncmeup/features/group/screens/manage_members_screen.dart';
import 'package:syncmeup/features/home/screens/home_screen.dart';
import 'package:syncmeup/features/profile/bloc/profile_bloc.dart';
import 'package:syncmeup/features/room/bloc/map_bloc.dart';
import 'package:syncmeup/features/room/bloc/room_bloc.dart';
import 'package:syncmeup/features/room/repository/pin_repository.dart';
import 'package:syncmeup/features/room/repository/room_repository.dart';
import 'package:syncmeup/features/room/repository/route_repository.dart';
import 'package:syncmeup/features/room/screens/room_history_screen.dart';
import 'package:syncmeup/features/room/screens/room_lobby_screen.dart';
import 'package:syncmeup/features/room/screens/room_map_screen.dart';
import 'package:syncmeup/features/room/widgets/sos_confirmation_sheet.dart';
import 'package:syncmeup/features/settings/screens/settings_screen.dart';
import 'package:syncmeup/features/sos/bloc/sos_bloc.dart';

const me = '00000000-0000-4000-8000-000000000001';
const other = '00000000-0000-4000-8000-000000000002';
const now = '2026-12-30T10:00:00Z';

class FakeMaps extends GoogleMapsFlutterPlatform {
  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) =>
      const SizedBox.expand(child: Text('map'));
}

class QuietChannels extends RoomChannelService {
  @override
  Stream<RoomSignal> watch(String roomId) => const Stream.empty();
}

class MemoryStore extends TripStore {
  final data = <String, String>{'stopped_room': 'room'};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> remove(String key) async => data.remove(key);
}

class SavedLogin extends EmptyLocalStorage {
  const SavedLogin();
  @override
  Future<bool> hasAccessToken() async => true;
  @override
  Future<String?> accessToken() async {
    String part(Map m) =>
        base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
    const user = {
      'id': me, 'aud': 'authenticated', 'created_at': now, //
      'app_metadata': {}, 'user_metadata': {}, 'email': 'me@example.com',
    };
    return jsonEncode({
      'access_token':
          '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'sub': me, 'exp': 4102444800})}.sig',
      'refresh_token': 'r', 'token_type': 'bearer', //
      'expires_in': 3600, 'expires_at': 4102444800, 'user': user,
    });
  }
}

String status = 'active';
bool smallPhone = false;
Object server(http.Request request) {
  final path = request.url.path;
  final room = {
    'id': 'room', 'group_id': 'group', 'created_by': me, //
    'name': 'Night walk', 'status': status, 'room_code': 'ABC234',
    'created_at': now, 'updated_at': now,
  };
  final group = {
    'id': 'group', 'name': 'Hikers', 'owner_id': me, //
    'created_at': now, 'updated_at': now,
  };
  if (path.endsWith('get_room_members')) {
    return [
      for (final (id, name) in [(me, 'Me'), (other, '')])
        {'id': id, 'room_id': 'room', 'user_id': id, 'joined_at': now, 'display_name': name},
    ];
  }
  if (path.endsWith('get_group_members')) {
    return [
      {'id': me, 'group_id': 'group', 'user_id': me, 'role': 'owner', 'joined_at': now, 'display_name': 'Me'},
    ];
  }
  if (path.endsWith('group_invite')) return {'invite_code': 'ABC234'};
  if (path.endsWith('get_room_routes')) {
    return [
      {'user_id': other, 'points': [[18.5, 73.8, 1000, false], [18.51, 73.8, 4600, true]]},
    ];
  }
  if (path.endsWith('/member_positions')) {
    return [
      {'user_id': other, 'room_id': 'room', 'lat': 18.5, 'lng': 73.8, 'is_paused': false, 'is_sos': true, 'updated_at': now},
    ];
  }
  if (path.endsWith('/shared_pins')) return [];
  final single = request.headers['accept']?.contains('object') == true ||
      request.url.queryParameters.containsKey('id');
  if (path.endsWith('/rooms')) return [room];
  if (path.endsWith('/groups')) return [group];
  if (path.endsWith('/room_members')) return [{'rooms': room}];
  if (path.endsWith('/users')) {
    return [
      {'id': me, 'google_uid': me, 'email': 'me@example.com', 'display_name': 'Me', 'created_at': now, 'updated_at': now},
    ];
  }
  throw StateError('Unexpected call: ${request.url} $single');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // The test font is much wider than real fonts and would break every layout.
    for (final (family, files) in [
      ('PlusJakartaSans', ['plus-jakarta-sans-700', 'plus-jakarta-sans-800']),
      ('Inter', ['inter-400', 'inter-500']),
    ]) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(rootBundle.load('assets/fonts/$file.ttf'));
      }
      await loader.load();
    }
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
        appName: 'SyncMe', packageName: 'x', version: '1.0.0', buildNumber: '1', buildSignature: '');
    GoogleMapsFlutterPlatform.instance = FakeMaps();
    Hive.init(Directory.systemTemp.createTempSync().path);
    await Hive.openBox<dynamic>('app_prefs');
    await Hive.openBox<dynamic>('chat_queue');
    await Supabase.initialize(
      url: 'https://test.supabase.co',
      anonKey: 'key',
      debug: false,
      httpClient: MockClient((r) async => http.Response(
          jsonEncode(server(r)), 200,
          headers: {'content-type': 'application/json'}, request: r)),
      authOptions: const FlutterAuthClientOptions(
          localStorage: SavedLogin(),
          detectSessionInUri: false,
          autoRefreshToken: false),
    );
  });

  Future<void> show(WidgetTester tester, Widget screen,
      {Future<void> Function()? then}) async {
    tester.view.physicalSize = const Size(1080, 2160);
    if (smallPhone) tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final connectivity = ConnectivityService();
    final nearby = NearbyService();
    final channels = QuietChannels();
    final store = MemoryStore();
    final api = TripApi(url: 'https://test.supabase.co', anonKey: 'key', token: () async => 't');
    final trip = TripCubit(store: store, api: api, nearby: nearby, connectivity: connectivity);
    final rooms = RoomRepository();
    final auth = AuthRepository();
    final router = GoRouter(initialLocation: '/home', routes: [
      GoRoute(path: '/home', builder: (_, _) => screen),
      GoRoute(path: '/other', builder: (_, _) => const Text('other')),
    ]);
    await tester.pumpWidget(MultiRepositoryProvider(
      providers: [
        RepositoryProvider<ConnectivityService>.value(value: connectivity),
        RepositoryProvider<NearbyService>.value(value: nearby),
        RepositoryProvider<RoomChannelService>.value(value: channels),
        RepositoryProvider.value(value: rooms),
        RepositoryProvider(create: (_) => PinRepository()),
        RepositoryProvider(create: (_) => RouteRepository()),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: trip),
          BlocProvider(create: (_) => RoomBloc(roomRepository: rooms, channels: channels)),
          BlocProvider(create: (_) => GroupBloc(groupRepository: GroupRepository())),
          BlocProvider(create: (_) => ProfileBloc(authRepository: auth)..add(const ProfileLoadRequested())),
          BlocProvider(create: (_) => AuthBloc(authRepository: auth, beforeSignOut: () async {}, afterSignOut: () async {})..add(const AuthStarted())),
          BlocProvider(create: (_) => SosBloc(store: store, sender: SosSender(store, api), wakeTracker: () {})),
          BlocProvider(
              create: (context) => MapBloc(
                  pins: context.read(), rooms: rooms, channels: channels, nearby: nearby, trip: trip)),
        ],
        child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    await then?.call();
    await tester.pumpWidget(const SizedBox());
    connectivity.dispose();
    await trip.close();
    await tester.pump(const Duration(seconds: 20));
  }

  testWidgets('home', (tester) => show(tester, const HomeScreen(), then: () async {
        expect(find.text('Hikers'), findsNWidgets(2)); // Group tile, and group of the live trip
        expect(find.textContaining('Live trip'), findsOneWidget);
      }));

  testWidgets('lobby of an active room', (tester) =>
      show(tester, const RoomLobbyScreen(roomId: 'room'), then: () async {
        expect(find.text('Open live map'), findsOneWidget);
      }));

  testWidgets('map with somebody who needs help', (tester) =>
      show(tester, const RoomMapScreen(roomId: 'room'), then: () async {
        expect(find.text('map'), findsOneWidget);
        expect(find.textContaining('A member needs help'), findsOneWidget);
        // The user tapped Stop here before, so nothing starts by itself.
        expect(find.text('Share my location'), findsOneWidget);
      }));

  testWidgets('route history', (tester) =>
      show(tester, const RoomHistoryScreen(roomId: 'room', roomName: 'Night walk'), then: () async {
        expect(find.text('1h 0m'), findsOneWidget);
        expect(find.text('1.1 km'), findsWidgets);
        await tester.tap(find.byIcon(LucideIcons.play));
        await tester.pump(const Duration(seconds: 15));
        expect(find.text('0h 30m'), findsOneWidget);
        await tester.pump(const Duration(seconds: 20));
        expect(find.text('1h 0m'), findsOneWidget);
      }));

  testWidgets('group, members, invite', (tester) async {
    await show(tester, const GroupDashboardScreen(groupId: 'group'));
    await show(tester, const ManageMembersScreen(groupId: 'group'));
    await show(tester, const InviteScreen(groupId: 'group'));
  });

  testWidgets('settings and chat list', (tester) async {
    await show(tester, const SettingsScreen());
    await show(tester, const ChatListScreen(), then: () async {
      expect(find.text('Night walk'), findsOneWidget);
    });
  });

  testWidgets('sign-in and first-run slides fit a small phone with large text',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // 360 x 640. An overflow fails the test inside show.
    smallPhone = true;
    addTearDown(() => smallPhone = false);
    await show(tester, const LoginScreen());
    await show(tester, const OnboardingScreen(), then: () async {
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Next'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
      }
    });
  });

  testWidgets('a pinned button stays above the keyboard', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: LakePage(
        bottom: ElevatedButton(onPressed: () {}, child: const Text('Save')),
        body: const TextField(),
      ),
    ));
    expect(tester.getRect(find.byType(ElevatedButton)).bottom,
        lessThanOrEqualTo(500));
  });

  testWidgets('the SOS sheet closes itself when the trigger opens a sheet',
      (tester) async {
    var sent = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => SosConfirmationSheet.show(context, onTrigger: () {
              sent++;
              // Like the location consent that sharing asks for.
              lakeConfirm(context, title: 'Share your location?', text: '', yes: 'Agree');
            }),
            child: const Text('SOS'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('SOS'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(sent, 1);
    expect(find.text('Sending SOS in'), findsNothing);
    expect(find.text('Share your location?'), findsOneWidget);
  });

  testWidgets('calling for help sends the SOS once, before the countdown ends',
      (tester) async {
    var sent = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                SosConfirmationSheet.show(context, onTrigger: () => sent++),
            child: const Text('SOS'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('SOS'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Send now and call 112'));
    expect(sent, 1);
    // The missing dialer is reported outside the test's fake clock.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    // There is no dialer in tests, so the user is told to call.
    expect(find.textContaining('Call 112 yourself'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(sent, 1);
  });
}
