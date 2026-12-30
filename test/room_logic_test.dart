import 'package:flutter_test/flutter_test.dart';
import 'package:syncmeup/core/services/nearby_service.dart';
import 'package:syncmeup/core/utils/route_utils.dart';
import 'package:syncmeup/features/room/model/pin_state.dart';

void main() {
  test('nearby proof needs the room key and the same connection', () {
    const a = MeshProof('key'), stranger = MeshProof('guess');
    final proof = a.make('token', 'u1');
    expect(a.check('token', 'u1', proof), isTrue);
    expect(a.check('other token', 'u1', proof), isFalse);
    expect(a.check('token', 'u2', proof), isFalse);
    expect(a.check('token', 'u1', stranger.make('token', 'u1')), isFalse);
  });

  test('route playback follows time, not the number of points', () {
    final track = RouteTrack.fromServer([
      [18.0, 73.0, 100, false],
      [18.1, 73.0, 110, true],
      [18.1, 73.0, 120, true],
      [18.2, 73.0, 200, false],
      [18.2, 73.0, 210, true],
    ]);
    expect(track.positionAt(99), isNull);
    expect(track.positionAt(105)!.latitude, closeTo(18.05, 1e-9));
    expect(track.positionAt(160)!.latitude, closeTo(18.15, 1e-9));
    expect(track.positionAt(999)!.latitude, 18.2);
    expect(track.pathAt(105), hasLength(2));
    expect(track.sosAt(115), 1);
    expect(track.sosAt(999), 2, reason: 'a lasting SOS counts once');
    expect(track.metresAt(999), closeTo(22239, 100));
  });

  test('a silent member is offline, an SOS stays visible', () {
    Map<String, dynamic> at(int minutesAgo, {bool sos = false}) => {
          'user_id': 'u2',
          'is_sos': sos,
          'timestamp': DateTime.now()
              .subtract(Duration(minutes: minutesAgo))
              .toUtc()
              .toIso8601String(),
        };
    PinState of(Map<String, dynamic> p) =>
        PinStateX.from(payload: p, currentUid: 'u1');
    expect(of(at(1)), PinState.other);
    expect(of(at(3)), PinState.offline);
    expect(of(at(3, sos: true)), PinState.sos);
  });
}
