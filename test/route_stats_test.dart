import 'package:flutter_test/flutter_test.dart';
import 'package:syncmeup/core/utils/route_utils.dart';

// 0.001 degrees of latitude is about 111 m.
RouteTrack track(List<List<num>> rows) => RouteTrack.fromServer([
      for (final r in rows) [r[0], 73.0, r[1], false],
    ]);

void main() {
  test('distance adds up the steps of one route', () {
    final t = track([[18.000, 0], [18.001, 60], [18.002, 120], [18.001, 180]]);
    expect(t.metres.last, closeTo(333, 3));
    expect(t.metresAt(-1), 0);
    expect(t.metresAt(130), closeTo(222, 2));
  });

  test('standing still for an hour adds no distance and no moving time', () {
    // The recorder stores a point every minute; each wobbles by about 5 m.
    final t = track([
      for (var i = 0; i < 60; i++) [18.0 + (i.isEven ? 0 : 0.00005), i * 60],
    ]);
    expect(t.metres.last, 0);
    expect(t.movingSeconds, 0);
    expect(t.averageSpeed, isNull);
  });

  test('slow real movement is still counted', () {
    // 6 m a step is under the wobble limit, but it leads away from the start.
    final t = track([for (var i = 0; i <= 50; i++) [18.0 + i * 0.000054, i * 5]]);
    expect(t.metres.last, closeTo(300, 12));
  });

  test('a gap is bridged by a straight line; same place and time add nothing',
      () {
    final t = track([[18.0, 0], [18.0, 0], [18.0, 1200], [18.1, 1200 + 1200]]);
    expect(t.metres.last, closeTo(11100, 50));
    expect(t.positionAt(0)!.latitude, 18.0);
    expect(t.positionAt(1800)!.latitude, closeTo(18.05, 1e-9));
  });

  test('average speed leaves out the stops', () {
    // 10 minutes at 5 m/s, a 30 minute break, 10 minutes more.
    final t = track([
      for (var i = 0; i <= 10; i++) [18.0 + i * 0.0027, i * 60],
      for (var i = 1; i <= 30; i++) [18.027, 600 + i * 60],
      for (var i = 1; i <= 10; i++) [18.027 + i * 0.0027, 2400 + i * 60],
    ]);
    expect(t.movingSeconds, 1200);
    expect(t.averageSpeed! * 3.6, closeTo(18, 0.3));
  });

  test('one point: a place, no distance, no speed', () {
    final t = track([[18.0, 100]]);
    expect(t.metres, [0]);
    expect(t.averageSpeed, isNull);
    expect(t.positionAt(99), isNull);
    expect(t.positionAt(100)!.latitude, 18.0);
    expect(t.pathAt(500), hasLength(1));
  });

  test('distance, time and speed are written in a readable way', () {
    expect(formatDistance(0), '0 m');
    expect(formatDistance(849.6), '850 m');
    expect(formatDistance(999), '999 m');
    expect(formatDistance(999.6), '1.0 km');
    expect(formatDistance(1000), '1.0 km');
    expect(formatDistance(1112), '1.1 km');
    expect(formatDistance(12345), '12.3 km');
    expect(formatDistance(99960), '100 km');
    expect(formatDistance(123456), '123 km');

    expect(formatDuration(0), '0h 0m');
    expect(formatDuration(-5), '0h 0m');
    expect(formatDuration(59), '0h 0m');
    expect(formatDuration(1800), '0h 30m');
    expect(formatDuration(3600), '1h 0m');
    expect(formatDuration(26 * 3600 + 5 * 60), '26h 5m');

    expect(formatSpeed(1.17), '4.2 km/h');
    expect(formatSpeed(2.77), '10 km/h');
    expect(formatSpeed(15), '54 km/h');
  });
}
