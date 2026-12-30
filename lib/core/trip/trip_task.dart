import 'dart:async';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import '../constants/supabase_constants.dart';
import 'trip_api.dart';
import 'trip_engine.dart';
import 'trip_models.dart';
import 'trip_store.dart';

@pragma('vm:entry-point')
void startTripTask() => FlutterForegroundTask.setTaskHandler(TripTask());

const stopButton = NotificationButton(id: 'stop', text: 'Stop sharing');

Future<Fix?> currentFix() async {
  try {
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );
    return Fix(p.latitude, p.longitude, p.accuracy, p.timestamp);
  } catch (_) {
    return null; // GPS is off, blocked, or found nothing in time.
  }
}

Future<int?> batteryLevel() async {
  try {
    return await Battery().batteryLevel;
  } catch (_) {
    return null;
  }
}

/// Runs inside the Android foreground service, so it keeps working when the
/// app is in the background or swiped away.
class TripTask extends TaskHandler {
  final _store = TripStore();
  HiveOutbox? _outbox;
  TripEngine? _engine;
  late final TripApi _api;
  String? _shownText;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    final login = BackgroundLogin(
      url: SupabaseConstants.supabaseUrl,
      anonKey: SupabaseConstants.supabaseAnonKey,
      storage: SharedSessionStorage(SupabaseConstants.supabaseUrl),
      onRenewed: () => FlutterForegroundTask.sendDataToMain({'type': 'login'}),
    );
    _api = TripApi(
      url: SupabaseConstants.supabaseUrl,
      anonKey: SupabaseConstants.supabaseAnonKey,
      token: login.token,
    );
    _outbox = await HiveOutbox.open();
    _engine = TripEngine(
      store: _store,
      outbox: _outbox!,
      api: _api,
      locate: currentFix,
      battery: batteryLevel,
    );
    await _work();
  }

  @override
  void onRepeatEvent(DateTime timestamp) => unawaited(_work());

  @override
  void onReceiveData(Object data) => unawaited(_work()); // Something changed.

  Future<void> _work() async {
    final engine = _engine;
    if (engine == null) return;
    if (await _store.session() == null) {
      await FlutterForegroundTask.stopService();
      return;
    }
    final tick = await engine.tick();
    if (tick == null) return;
    FlutterForegroundTask.sendDataToMain({
      'type': 'tick',
      'link': tick.link.name,
      'waiting': tick.waiting,
      'battery': tick.battery,
      'over': tick.over,
      if (tick.fix != null) ...{
        'latitude': tick.fix!.latitude,
        'longitude': tick.fix!.longitude,
        'time': tick.fix!.time.toUtc().toIso8601String(),
      },
    });
    if (tick.over != null) {
      await FlutterForegroundTask.stopService();
      return;
    }
    await _show(tick);
  }

  Future<void> _show(TripTick tick) async {
    final trip = await _store.session();
    if (trip == null) return;
    final request = await _store.sos();
    final text = request != null && !request.cancelled
        ? 'SOS is active. Open SyncMe to cancel it.'
        : tick.link == Link.signedOut
            ? 'Open SyncMe and sign in again to keep sharing.'
            : trip.paused
                ? 'Paused. Your group sees your last location.'
                : tick.link == Link.offline
                    ? 'No connection. Your route is saved on this phone.'
                    : tick.fix == null
                        ? 'Looking for your location. Is GPS turned on?'
                        : 'Your group can see your live location.';
    if (text == _shownText) return;
    _shownText = text;
    await FlutterForegroundTask.updateService(notificationText: text);
  }

  @override
  void onNotificationButtonPressed(String id) => unawaited(_stop());

  Future<void> _stop() async {
    final trip = await _store.session();
    final request = await _store.sos();
    // Never let a stray tap hide someone who asked for help.
    if (request != null && !request.cancelled) return;
    if (trip != null) {
      await _store.saveStoppedRoom(trip.roomId);
      await _store.savePendingStop(trip.roomId);
      await _store.clearSession();
      FlutterForegroundTask.sendDataToMain({'type': 'stopped'});
      try {
        await _api.rpc('stop_sharing', {'p_room_id': trip.roomId});
        await _store.clearPendingStop();
      } catch (_) {
        // The app sends it the next time it is online.
      }
    }
    await FlutterForegroundTask.stopService();
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {
    _engine = null;
    await _outbox?.close();
  }
}
