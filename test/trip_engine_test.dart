import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show LocalStorage;
import 'package:syncmeup/core/trip/trip_api.dart';
import 'package:syncmeup/core/trip/trip_engine.dart';
import 'package:syncmeup/core/trip/trip_models.dart';
import 'package:syncmeup/core/trip/trip_store.dart';

class MemoryStore extends TripStore {
  final data = <String, String>{};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> remove(String key) async => data.remove(key);
}

class MemoryOutbox implements Outbox {
  final points = <TrackPoint>[];
  @override
  Future<void> add(TrackPoint point) async => points.add(point);
  @override
  List<TrackPoint> batch(String userId, {int limit = 200}) {
    final mine = points.where((p) => p.userId == userId);
    if (mine.isEmpty) return [];
    return mine
        .where((p) => p.roomId == mine.first.roomId)
        .take(limit)
        .toList();
  }

  @override
  int count(String userId) => points.where((p) => p.userId == userId).length;
  @override
  Future<void> removeAll(Iterable<String> ids) async =>
      points.removeWhere((p) => ids.contains(p.id));
}

class MemoryLogin extends LocalStorage {
  String? raw;
  MemoryLogin(this.raw);
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasAccessToken() async => raw != null;
  @override
  Future<String?> accessToken() async => raw;
  @override
  Future<void> removePersistedSession() async => raw = null;
  @override
  Future<void> persistSession(String s) async => raw = s;
}

void main() {
  late MemoryStore store;
  late MemoryOutbox outbox;
  late List<(String, Map<String, dynamic>)> calls;
  late bool online;
  late String status;
  late Map<String, dynamic> sosReply;
  late Fix? fix;
  late TripEngine engine;
  Future<void> Function()? duringCall;
  var clock = DateTime(2027);

  List<Map<String, dynamic>> sent(String name) =>
      [for (final c in calls) if (c.$1 == name) c.$2];
  List<Map<String, dynamic>> live() => [
        for (final c in sent('report_location'))
          if (c['p_live'] != null) c['p_live'] as Map<String, dynamic>,
      ];
  int uploaded() => sent('report_location')
      .fold(0, (n, c) => n + (c['p_points'] as List).length);

  void moveTo(double lat, {double accuracy = 5}) {
    clock = clock.add(const Duration(seconds: 15));
    fix = Fix(lat, 73, accuracy, clock);
  }

  setUp(() async {
    store = MemoryStore();
    outbox = MemoryOutbox();
    calls = [];
    online = true;
    status = 'active';
    sosReply = {'id': 's1', 'notified_count': 2};
    duringCall = null;
    moveTo(18);
    final api = TripApi(
      url: 'https://x.test',
      anonKey: 'k',
      token: () async => 't',
      client: MockClient((req) async {
        final name = req.url.pathSegments.last;
        await duringCall?.call();
        if (!online) throw http.ClientException('no network');
        calls.add((name, jsonDecode(req.body) as Map<String, dynamic>));
        return http.Response(
            jsonEncode(name.contains('sos') ? sosReply : {'status': status}),
            200);
      }),
    );
    engine = TripEngine(
      store: store,
      outbox: outbox,
      api: api,
      locate: () async => fix,
      battery: () async => 80,
      sos: SosSender(store, api, now: () => clock),
    );
    await store.saveSession(
        const TripSession(roomId: 'r1', roomName: 'Trek', userId: 'u1'));
  });

  test('does nothing without a trip', () async {
    await store.clearSession();
    expect(await engine.tick(), isNull);
    expect(calls, isEmpty);
  });

  test('keeps the route while offline and delivers it once', () async {
    online = false;
    for (var i = 0; i < 4; i++) {
      moveTo(18 + i * 0.001);
      expect((await engine.tick())!.link, Link.offline);
    }
    expect(outbox.points, hasLength(4));
    online = true;
    moveTo(18.004);
    final tick = await engine.tick();
    expect(tick!.link, Link.online);
    expect(tick.waiting, 0);
    expect(uploaded(), 5);
  });

  test('records movement, skips standing still and wild GPS readings',
      () async {
    await engine.tick();
    moveTo(18.00001); // about one metre
    await engine.tick();
    moveTo(18.5, accuracy: 900);
    await engine.tick();
    expect(uploaded(), 1);
    expect(live(), hasLength(3), reason: 'the live position still goes out');
  });

  test('pause hides the position, SOS shows it again', () async {
    await store.saveSession((await store.session())!.withPaused(true));
    await engine.tick();
    expect(live().single, {'is_paused': true, 'battery_pct': 80});
    expect(uploaded(), 0);
    await store
        .saveSos(const SosRequest(id: 's1', roomId: 'r1', userId: 'u1'));
    await engine.tick();
    expect(live().last['latitude'], 18);
    expect(live().last['is_paused'], false);
  });

  test('without GPS no fresh position is claimed', () async {
    fix = null;
    await engine.tick();
    expect(live(), isEmpty);
  });

  test('stops when the server says the trip is over', () async {
    status = 'ended';
    expect((await engine.tick())!.over, 'ended');
    expect(await store.session(), isNull);
    expect(outbox.points, isEmpty);
  });

  test('a trip started during the last report is kept', () async {
    status = 'ended';
    duringCall = () => store.saveSession(
        const TripSession(roomId: 'r2', roomName: 'New', userId: 'u1'));
    await engine.tick();
    expect((await store.session())!.roomId, 'r2');
  });

  test('stop during the GPS search sends nothing', () async {
    final slow = TripEngine(
      store: store,
      outbox: outbox,
      api: engine.api,
      battery: () async => 80,
      locate: () async {
        await store.clearSession();
        return fix;
      },
    );
    expect(await slow.tick(), isNull);
    expect(calls, isEmpty);
    expect(outbox.points, isEmpty);
  });

  group('SOS', () {
    const request = SosRequest(id: 's1', roomId: 'r1', userId: 'u1');

    test('is repeated until delivered, then not again', () async {
      await store.saveSos(request);
      online = false;
      await engine.tick();
      expect(await store.receipt(), isNull);
      online = true;
      await engine.tick();
      await engine.tick();
      expect((await store.receipt())!.notified, 2);
      expect(sent('trigger-sos'), hasLength(1));
    });

    test('is repeated slowly while no phone was reached', () async {
      sosReply = {'id': 's1', 'notified_count': 0};
      await store.saveSos(request);
      await engine.tick();
      await engine.tick();
      expect(sent('trigger-sos'), hasLength(1));
      clock = clock.add(const Duration(seconds: 61));
      await engine.tick();
      expect(sent('trigger-sos'), hasLength(2));
    });

    test('cancel during sending is not lost', () async {
      await store.saveSos(request);
      duringCall = () => store.saveSos(request.cancel());
      await engine.sos.flush();
      expect(await store.receipt(), isNull);
      duringCall = null;
      await engine.sos.flush();
      expect(sent('cancel-sos'), hasLength(1));
      expect((await store.receipt())!.cancelled, isTrue);
    });
  });

  group('background login', () {
    String login(String access, int secondsLeft, [String refresh = 'r1']) =>
        jsonEncode({
          'access_token': access,
          'refresh_token': refresh,
          'expires_at':
              DateTime.now().millisecondsSinceEpoch ~/ 1000 + secondsLeft,
        });

    BackgroundLogin make(MemoryLogin storage, http.Response reply,
            {void Function()? during, void Function()? renewed}) =>
        BackgroundLogin(
          url: 'https://x.test',
          anonKey: 'k',
          storage: storage,
          onRenewed: renewed ?? () {},
          client: MockClient((_) async {
            during?.call();
            return reply;
          }),
        );

    test('renews an old login and tells the app', () async {
      final storage = MemoryLogin(login('old', 5));
      var told = false;
      final token = await make(
              storage, http.Response(login('new', 3600, 'r2'), 200),
              renewed: () => told = true)
          .token();
      expect(token, 'new');
      expect(told, isTrue);
      expect(storage.raw, contains('new'));
    });

    test('uses the login the app renewed at the same moment', () async {
      final storage = MemoryLogin(login('old', 5));
      final token = await make(storage, http.Response('{}', 400),
              during: () => storage.raw = login('app', 3600, 'r2'))
          .token();
      expect(token, 'app');
    });

    test('does not bring back a login after sign-out', () async {
      final storage = MemoryLogin(login('old', 5));
      await expectLater(
        make(storage, http.Response(login('new', 3600, 'r2'), 200),
            during: () => storage.raw = null).token(),
        throwsA(isA<SignedOutException>()),
      );
      expect(storage.raw, isNull);
    });

    test('a server problem is not a sign-out', () async {
      await expectLater(
        make(MemoryLogin(login('old', 5)), http.Response('', 503)).token(),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
