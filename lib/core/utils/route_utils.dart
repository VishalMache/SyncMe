import 'package:geolocator/geolocator.dart' show GeolocatorPlatform;
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// The recorded route of one member, in time order.
class RouteTrack {
  final List<LatLng> points;

  /// Seconds since 1970, one for each point.
  final List<double> times;
  final List<bool> sos;

  /// Distance from the start in metres, one for each point.
  final List<double> metres;

  RouteTrack(this.points, this.times, this.sos)
      : assert(points.length == times.length && points.length == sos.length),
        metres = _distances(points);

  /// Reads `[[lat, lng, epoch, sos], ...]` from the server.
  factory RouteTrack.fromServer(List rows) => RouteTrack(
        [
          for (final r in rows)
            LatLng((r[0] as num).toDouble(), (r[1] as num).toDouble()),
        ],
        [for (final r in rows) (r[2] as num).toDouble()],
        [for (final r in rows) r[3] == true],
      );

  static List<double> _distances(List<LatLng> points) {
    final result = <double>[];
    for (var i = 0; i < points.length; i++) {
      result.add(i == 0
          ? 0
          : result[i - 1] +
              GeolocatorPlatform.instance.distanceBetween(
                points[i - 1].latitude,
                points[i - 1].longitude,
                points[i].latitude,
                points[i].longitude,
              ));
    }
    return result;
  }

  /// Number of points recorded up to [time].
  int countAt(double time) {
    var low = 0, high = times.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      times[mid] <= time ? low = mid + 1 : high = mid;
    }
    return low;
  }

  /// Where the member was at [time], between two points if needed.
  /// Null before the member's route starts.
  LatLng? positionAt(double time) {
    final n = countAt(time);
    if (n == 0) return null;
    if (n == points.length) return points.last;
    final a = points[n - 1], b = points[n];
    final part = (time - times[n - 1]) / (times[n] - times[n - 1]);
    return LatLng(a.latitude + (b.latitude - a.latitude) * part,
        a.longitude + (b.longitude - a.longitude) * part);
  }

  /// The walked line up to [time].
  List<LatLng> pathAt(double time) {
    final n = countAt(time);
    if (n == 0) return const [];
    return [...points.take(n), if (n < points.length) positionAt(time)!];
  }

  double metresAt(double time) {
    final n = countAt(time);
    return n == 0 ? 0 : metres[n - 1];
  }

  /// How often an SOS began up to [time].
  int sosAt(double time) {
    var count = 0;
    final n = countAt(time);
    for (var i = 0; i < n; i++) {
      if (sos[i] && (i == 0 || !sos[i - 1])) count++;
    }
    return count;
  }
}

LatLngBounds? boundsOf(Iterable<LatLng> points) {
  if (points.isEmpty) return null;
  var south = 90.0, west = 180.0, north = -90.0, east = -180.0;
  for (final p in points) {
    if (p.latitude < south) south = p.latitude;
    if (p.latitude > north) north = p.latitude;
    if (p.longitude < west) west = p.longitude;
    if (p.longitude > east) east = p.longitude;
  }
  return LatLngBounds(
      southwest: LatLng(south, west), northeast: LatLng(north, east));
}
