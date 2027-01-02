import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:syncmeup/core/utils/route_utils.dart';
import 'package:syncmeup/features/room/bloc/map_bloc.dart';
import 'package:syncmeup/features/room/widgets/member_detail_sheet.dart';

void main() {
  test('the box around points', () {
    expect(boundsOf([]), isNull);
    final one = boundsOf([const LatLng(18.5, 73.8)])!;
    expect(one.southwest, one.northeast);
    final box = boundsOf(const [LatLng(18.5, 73.9), LatLng(18.7, 73.8), LatLng(18.6, 73.85)])!;
    expect(box.southwest, const LatLng(18.5, 73.8));
    expect(box.northeast, const LatLng(18.7, 73.9));
  });

  test('what "See everyone" fits', () {
    const state = MapState(myLatLng: LatLng(1, 1), rawLocations: {
      'a': {'latitude': 2, 'longitude': 3.5},
      'b': {'is_sos': true}, // no position yet
    });
    expect(state.positions, {'a': const LatLng(2, 3.5)});
    expect(state.fitPoints, const [LatLng(2, 3.5), LatLng(1, 1)]);
    expect(const MapState().fitPoints, isEmpty);
  });

  test('last seen', () {
    final now = DateTime.utc(2027, 1, 2, 12);
    String? at(Duration ago) => lastSeenText(
        {'timestamp': now.subtract(ago).toIso8601String()}, now: now);
    expect(at(const Duration(seconds: 59)), isNull);
    expect(at(const Duration(minutes: 4, seconds: 30)), 'Last seen 4 min ago');
    expect(at(const Duration(hours: 2)), 'Last seen 2 h ago');
    expect(at(const Duration(days: 3)), 'Last seen 3 d ago');
    expect(lastSeenText({}), isNull);
    expect(lastSeenText({'timestamp': 'rubbish'}), isNull);
  });

  test('distance', () {
    expect(distanceText(849.6), '850 m away');
    expect(distanceText(2440), '2.4 km away');
  });
}
