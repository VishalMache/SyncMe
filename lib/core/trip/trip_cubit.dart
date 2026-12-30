import 'dart:async';
import 'dart:io';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/supabase_constants.dart';
import '../services/connectivity_service.dart';
import '../services/nearby_service.dart';
import 'trip_api.dart';
import 'trip_engine.dart';
import 'trip_models.dart';
import 'trip_store.dart';
import 'trip_task.dart';

class TripState extends Equatable {
  /// Null when this phone is not sharing its location.
  final TripSession? trip;
  final Link link;

  /// Route points saved on the phone that the server does not have yet.
  final int waiting;
  final LatLng? position;

  /// Why sharing stopped, when the user did not stop it in the app.
  final String? notice;

  const TripState({
    this.trip,
    this.link = Link.online,
    this.waiting = 0,
    this.position,
    this.notice,
  });

  bool isSharing(String roomId) => trip?.roomId == roomId;

  @override
  List<Object?> get props =>
      [trip?.roomId, trip?.paused, link, waiting, position, notice];
}

/// The app's side of location sharing. The work itself happens in [TripTask].
class TripCubit extends Cubit<TripState> {
  final TripStore store;
  final TripApi api;
  final NearbyService _nearby;
  late final StreamSubscription<bool> _onlineSub;

  TripCubit({
    required this.store,
    required this.api,
    required NearbyService nearby,
    required ConnectivityService connectivity,
  })  : _nearby = nearby,
        super(const TripState()) {
    FlutterForegroundTask.addTaskDataCallback(_onTaskData);
    _onlineSub = connectivity.onConnectivityChanged
        .where((online) => online)
        .listen((_) => sendLeftovers());
  }

  /// Token for calls made by the app itself.
  static Future<String> appToken() async {
    final auth = Supabase.instance.client.auth;
    var session = auth.currentSession;
    if (session == null) throw SignedOutException();
    if (session.isExpired) session = (await auth.refreshSession()).session;
    if (session == null) throw SignedOutException();
    return session.accessToken;
  }

  static void configureService() => FlutterForegroundTask.init(
        androidNotificationOptions: AndroidNotificationOptions(
          channelId: 'syncme_trip',
          channelName: 'Location sharing',
          channelDescription: 'Shown while your group can see your location.',
          onlyAlertOnce: true,
        ),
        iosNotificationOptions:
            const IOSNotificationOptions(showNotification: true),
        foregroundTaskOptions: ForegroundTaskOptions(
          eventAction: ForegroundTaskEventAction.repeat(15000),
        ),
      );

  /// Starts sharing with [roomId]. Location permission must be granted already.
  /// Returns false when Android refused to start the tracker.
  Future<bool> start({
    required String roomId,
    required String roomName,
    required String userId,
    String? meshKey,
  }) async {
    if (state.trip != null && !state.isSharing(roomId)) await stop();
    await store.saveSession(TripSession(
      roomId: roomId,
      roomName: roomName,
      userId: userId,
      meshKey: meshKey,
    ));
    if (await store.pendingStop() == roomId) await store.clearPendingStop();
    await store.remove('stopped_room');
    return _run();
  }

  Future<bool> _run() async {
    final trip = await store.session();
    if (trip == null) return false;
    if (await FlutterForegroundTask.isRunningService) {
      FlutterForegroundTask.sendDataToTask('reload');
    } else {
      final result = await FlutterForegroundTask.startService(
        serviceId: 2201,
        notificationTitle: 'Sharing location: ${trip.roomName}',
        notificationText: 'Starting...',
        notificationButtons: const [stopButton],
        callback: startTripTask,
      );
      if (result is ServiceRequestFailure) {
        debugPrint('Tracker did not start: ${result.error}');
        await store.clearSession();
        emit(const TripState());
        return false;
      }
    }
    emit(TripState(trip: trip));
    if (Platform.isAndroid && trip.meshKey != null) {
      unawaited(_nearby.start(
          roomId: trip.roomId, userId: trip.userId, meshKey: trip.meshKey!));
    }
    return true;
  }

  /// Stop tapped by the user.
  Future<void> stopByUser() async {
    final trip = state.trip;
    if (trip != null) await store.saveStoppedRoom(trip.roomId);
    await stop();
  }

  Future<void> stop({String? notice}) async {
    final trip = await store.session() ?? state.trip;
    await store.clearSession();
    if (trip != null) await store.savePendingStop(trip.roomId);
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
    await _nearby.stop();
    emit(TripState(notice: notice));
    await sendLeftovers();
  }

  Future<void> setPaused(bool paused) async {
    final trip = await store.session();
    if (trip == null) return;
    final changed = trip.withPaused(paused);
    await store.saveSession(changed);
    emit(TripState(
      trip: changed,
      link: state.link,
      waiting: state.waiting,
      position: state.position,
    ));
    FlutterForegroundTask.sendDataToTask('reload');
  }

  /// After launch: continue the trip the phone was on, if it is still [userId]'s.
  Future<void> restore(String userId) async {
    final trip = await store.session();
    if (trip == null || trip.userId != userId) {
      if (trip != null ||
          await FlutterForegroundTask.isRunningService) {
        await store.clearSession();
        await FlutterForegroundTask.stopService();
      }
      emit(const TripState());
      await sendLeftovers();
      return;
    }
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse) {
      await _run();
    } else {
      await stop(notice: 'Location sharing stopped: permission was removed.');
    }
  }

  /// Delivers what an earlier trip could not send. The tracker does this while
  /// it runs, so the app only steps in when it does not.
  Future<void> sendLeftovers() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null || await FlutterForegroundTask.isRunningService) return;
    HiveOutbox? outbox;
    try {
      final stopped = await store.pendingStop();
      if (stopped != null) {
        await api.rpc('stop_sharing', {'p_room_id': stopped});
        await store.clearPendingStop();
      }
      outbox = await HiveOutbox.open();
      await TripEngine.flushOutbox(outbox, api, userId);
    } catch (e) {
      debugPrint('Leftover trip data stays on the phone for now: $e');
    } finally {
      await outbox?.close();
    }
  }

  void _onTaskData(Object data) {
    if (data is! Map || isClosed) return;
    switch (data['type']) {
      case 'login':
        unawaited(_adoptLogin());
      case 'stopped':
        unawaited(_nearby.stop());
        emit(const TripState());
      case 'tick':
        _onTick(data);
    }
  }

  Future<void> _onTick(Map data) async {
    final over = data['over'] as String?;
    if (over != null) {
      await _nearby.stop();
      emit(TripState(
        notice: switch (over) {
          'ended' => 'The trip has ended. Location sharing is off.',
          _ => 'You are no longer in this room. Location sharing is off.',
        },
      ));
      return;
    }
    final trip = state.trip;
    if (trip == null) return;
    final lat = data['latitude'] as double?;
    final lng = data['longitude'] as double?;
    emit(TripState(
      trip: trip,
      link: Link.values.byName(data['link'] as String),
      waiting: data['waiting'] as int,
      position: lat == null ? state.position : LatLng(lat, lng!),
    ));
    final request = await store.sos();
    final inDanger = request != null && !request.cancelled;
    if (lat != null && (!trip.paused || inDanger)) {
      await _nearby.send({
        'user_id': trip.userId,
        'latitude': lat,
        'longitude': lng,
        'battery_pct': data['battery'],
        'is_paused': false,
        'is_sos': inDanger,
        'timestamp': data['time'],
      });
    }
  }

  /// The tracker renewed the login. Use the new one, because the old one can
  /// be used only once.
  Future<void> _adoptLogin() async {
    try {
      final client = Supabase.instance.client;
      final raw = await SharedSessionStorage(SupabaseConstants.supabaseUrl)
          .accessToken();
      if (raw == null) return;
      final result = await client.auth.recoverSession(raw);
      await client.realtime.setAuth(result.session?.accessToken);
    } catch (e) {
      debugPrint('Could not adopt the renewed login: $e');
    }
  }

  @override
  Future<void> close() {
    // The tracker keeps running on purpose.
    FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    _onlineSub.cancel();
    return super.close();
  }
}
