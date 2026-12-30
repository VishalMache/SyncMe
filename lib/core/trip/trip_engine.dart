import 'package:geolocator/geolocator.dart' show GeolocatorPlatform;
import 'package:uuid/uuid.dart';
import 'trip_api.dart';
import 'trip_models.dart';
import 'trip_store.dart';

enum Link { online, offline, signedOut }

/// Result of one [TripEngine.tick].
class TripTick {
  final Fix? fix;
  final Link link;
  final int waiting;
  final int? battery;

  /// `ended`, `left` or `not_member` when the server says the trip is over.
  final String? over;

  const TripTick({
    this.fix,
    this.link = Link.online,
    this.waiting = 0,
    this.battery,
    this.over,
  });
}

/// Sends the current SOS request until the server answers it.
/// Used by the app and by the tracker, whichever gets through first.
class SosSender {
  final TripStore store;
  final TripApi api;
  final DateTime Function() now;
  DateTime? _lastResend;

  SosSender(this.store, this.api, {this.now = DateTime.now});

  Future<void> flush() async {
    final request = await store.sos();
    if (request == null) return;
    final receipt = await store.receipt();
    if (receipt != null && receipt.answers(request)) {
      // Delivered, but no phone took the notification. Keep trying slowly.
      final unheard = !request.cancelled &&
          receipt.error == null &&
          receipt.notified == 0;
      final last = _lastResend;
      if (!unheard) return;
      if (last != null && now().difference(last).inSeconds < 60) return;
    }
    _lastResend = now();

    final reply = request.cancelled
        ? await api.function(
            'cancel-sos', {'id': request.id, 'room_id': request.roomId})
        : await api.function('trigger-sos', {
            'id': request.id,
            'room_id': request.roomId,
            'latitude': request.latitude,
            'longitude': request.longitude,
          });

    // The user may have cancelled while the request was on its way.
    final current = await store.sos();
    if (current?.id != request.id || current?.cancelled != request.cancelled) {
      return;
    }
    await store.saveReceipt(SosReceipt(
      id: request.id,
      cancelled: request.cancelled,
      notified: reply['notified_count'] as int? ?? 0,
      error: reply['error'] as String?,
    ));
  }
}

/// Records and reports this phone's position. Holds no Flutter or plugin state,
/// so it can be tested without a phone.
class TripEngine {
  static const _minMetres = 5.0;
  static const _maxGap = Duration(seconds: 60);
  static const _maxAccuracy = 100.0;

  final TripStore store;
  final Outbox outbox;
  final TripApi api;
  final SosSender sos;
  final Future<Fix?> Function() locate;
  final Future<int?> Function() battery;

  Fix? _lastRecorded;
  String? _lastRoom;
  bool _busy = false;

  TripEngine({
    required this.store,
    required this.outbox,
    required this.api,
    required this.locate,
    required this.battery,
    SosSender? sos,
  }) : sos = sos ?? SosSender(store, api);

  /// One round of work. Returns null when there is nothing to do.
  Future<TripTick?> tick() async {
    if (_busy) return null;
    _busy = true;
    try {
      return await _tick();
    } finally {
      _busy = false;
    }
  }

  Future<TripTick?> _tick() async {
    var trip = await store.session();
    if (trip == null) return null;
    final request = await store.sos();
    final inDanger =
        request != null && !request.cancelled && request.roomId == trip.roomId;
    // Someone who needs help must be findable, even if they paused earlier.
    final hidden = trip.paused && !inDanger;

    Fix? fix;
    if (!hidden) {
      fix = await locate();
      // The user may have stopped or paused while the GPS was searching.
      final after = await store.session();
      if (after == null || after.roomId != trip.roomId) return null;
      if (after.paused && !trip.paused && !inDanger) fix = null;
      trip = after;
      if (fix != null) await _record(trip, fix, inDanger);
    }

    final charge = await battery();
    var link = Link.online;
    String? over;
    try {
      // An SOS problem must not stop the position from going out.
      Object? sosProblem;
      try {
        await sos.flush();
      } catch (e) {
        sosProblem = e;
      }
      over = await _report(trip, fix, charge, hidden: trip.paused && !inDanger);
      if (sosProblem is SignedOutException) throw sosProblem;
    } on SignedOutException {
      link = Link.signedOut;
    } catch (_) {
      link = Link.offline;
    }
    if (over != null) {
      // Only clear the trip that ended, not one started in the meantime.
      if ((await store.session())?.roomId == trip.roomId) {
        await store.clearSession();
      }
      if (request?.roomId == trip.roomId) await store.clearSos();
    }
    return TripTick(
      fix: fix,
      link: link,
      waiting: outbox.count(trip.userId),
      battery: charge,
      over: over,
    );
  }

  Future<void> _record(TripSession trip, Fix fix, bool inDanger) async {
    if (fix.accuracy > _maxAccuracy) return;
    final last = _lastRoom == trip.roomId ? _lastRecorded : null;
    if (last != null) {
      final moved = GeolocatorPlatform.instance.distanceBetween(last.latitude,
          last.longitude, fix.latitude, fix.longitude);
      if (moved < _minMetres && fix.time.difference(last.time) < _maxGap) {
        return;
      }
    }
    await outbox.add(TrackPoint(
      id: const Uuid().v4(),
      roomId: trip.roomId,
      userId: trip.userId,
      fix: fix,
      sos: inDanger,
    ));
    _lastRecorded = fix;
    _lastRoom = trip.roomId;
  }

  Future<String?> _report(TripSession trip, Fix? fix, int? charge,
      {required bool hidden}) async {
    // The live position goes first: after hours offline it matters most.
    // Without a fix nothing is sent, so others correctly see it getting old.
    final live = hidden
        ? {'is_paused': true, 'battery_pct': charge}
        : fix == null
            ? null
            : {
                'latitude': fix.latitude,
                'longitude': fix.longitude,
                'accuracy': fix.accuracy,
                'battery_pct': charge,
                'is_paused': false,
              };
    final reply = await api.rpc('report_location',
        {'p_room_id': trip.roomId, 'p_points': [], 'p_live': live});
    final status = reply['status'] as String?;
    final over = switch (status) {
      'ended' || 'left' || 'not_member' => status,
      _ => null,
    };
    // When over, send everything: this is the last chance in this run.
    await flushOutbox(outbox, api, trip.userId, maxBatches: over == null ? 5 : 100);
    return over;
  }

  /// Sends stored points, of this or an earlier trip. A point is deleted only
  /// after the server answered, and its id makes a repeat harmless.
  static Future<void> flushOutbox(Outbox outbox, TripApi api, String userId,
      {int maxBatches = 100}) async {
    for (var i = 0; i < maxBatches; i++) {
      final batch = outbox.batch(userId);
      if (batch.isEmpty) return;
      await api.rpc('report_location', {
        'p_room_id': batch.first.roomId,
        'p_points': [for (final p in batch) p.toServer()],
        'p_live': null,
      });
      await outbox.removeAll(batch.map((p) => p.id));
    }
  }
}
