import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'trip_models.dart';

/// Small values shared by the app and the background tracker.
///
/// Every read goes to disk, because the two run in separate isolates and do
/// not share memory.
class TripStore {
  Future<String?> read(String key) =>
      FlutterForegroundTask.getData<String>(key: key);
  Future<void> write(String key, String value) =>
      FlutterForegroundTask.saveData(key: key, value: value);
  Future<void> remove(String key) =>
      FlutterForegroundTask.removeData(key: key);

  Future<TripSession?> session() async {
    final raw = await read('trip');
    return raw == null ? null : TripSession.decode(raw);
  }

  Future<void> saveSession(TripSession s) => write('trip', s.encode());
  Future<void> clearSession() => remove('trip');

  // The request is written only by the app and the receipt by whoever got the
  // answer, so neither side can overwrite what the other one knows.
  Future<SosRequest?> sos() async {
    final raw = await read('sos');
    return raw == null ? null : SosRequest.decode(raw);
  }

  Future<void> saveSos(SosRequest s) => write('sos', s.encode());

  Future<SosReceipt?> receipt() async {
    final raw = await read('sos_receipt');
    return raw == null ? null : SosReceipt.decode(raw);
  }

  Future<void> saveReceipt(SosReceipt r) => write('sos_receipt', r.encode());

  Future<void> clearSos() async {
    await remove('sos');
    await remove('sos_receipt');
  }

  /// Room where the user tapped Stop. Opening its map must not share again.
  Future<String?> stoppedRoom() => read('stopped_room');
  Future<void> saveStoppedRoom(String roomId) => write('stopped_room', roomId);

  /// Room whose "stopped sharing" message has not reached the server yet.
  Future<String?> pendingStop() => read('pending_stop');
  Future<void> savePendingStop(String roomId) => write('pending_stop', roomId);
  Future<void> clearPendingStop() => remove('pending_stop');
}

/// Route points on disk until the server confirms them.
///
/// Only one isolate may have it open: the tracker while it runs, otherwise the app.
abstract class Outbox {
  /// Oldest points of [userId] that all belong to one room.
  List<TrackPoint> batch(String userId, {int limit = 200});
  int count(String userId);
  Future<void> add(TrackPoint point);
  Future<void> removeAll(Iterable<String> ids);
}

class HiveOutbox implements Outbox {
  // About three days of constant movement.
  static const _capacity = 20000;
  final Box<String> _box;
  HiveOutbox._(this._box);

  static Future<HiveOutbox> open() async {
    await Hive.initFlutter();
    return HiveOutbox._(await Hive.openBox<String>('route_outbox'));
  }

  Future<void> close() => _box.close();

  @override
  Future<void> add(TrackPoint point) async {
    // Keys start with the time, and Hive keeps keys sorted, so order is kept.
    final time = point.fix.time.millisecondsSinceEpoch.toString();
    await _box.put('${time.padLeft(15, '0')}|${point.id}', point.encode());
    if (_box.length > _capacity) await _box.deleteAt(0);
  }

  @override
  List<TrackPoint> batch(String userId, {int limit = 200}) {
    final result = <TrackPoint>[];
    for (final raw in _box.values) {
      final p = TrackPoint.decode(raw);
      if (p.userId != userId) continue;
      if (result.isNotEmpty && p.roomId != result.first.roomId) continue;
      result.add(p);
      if (result.length == limit) break;
    }
    return result;
  }

  @override
  int count(String userId) =>
      _box.values.where((raw) => raw.contains(userId)).length;

  @override
  Future<void> removeAll(Iterable<String> ids) {
    final done = ids.toSet();
    return _box.deleteAll(_box.keys
        .cast<String>()
        .where((k) => done.contains(k.split('|').last))
        .toList());
  }
}

/// Keeps the login where both isolates can read the newest copy.
class SharedSessionStorage extends LocalStorage {
  final String key;
  SharedSessionStorage(String supabaseUrl)
      // Same key as the Supabase default, so existing logins keep working.
      : key = 'sb-${Uri.parse(supabaseUrl).host.split('.').first}-auth-token';

  Future<SharedPreferences> _fresh() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return prefs;
  }

  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasAccessToken() async => (await _fresh()).containsKey(key);
  @override
  Future<String?> accessToken() async => (await _fresh()).getString(key);
  @override
  Future<void> removePersistedSession() async => (await _fresh()).remove(key);
  @override
  Future<void> persistSession(String persistSessionString) async =>
      (await _fresh()).setString(key, persistSessionString);
}
