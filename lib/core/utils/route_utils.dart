import 'package:geolocator/geolocator.dart' show GeolocatorPlatform;
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// The recorded route of one member, in time order.
class RouteTrack {
  final List<LatLng> points;

  /// Seconds since 1970, one for each point.
  final List<double> times;
  final List<bool> sos;

  /// Distance from the start in metres, one for each point.
  final List<double> metres = [];

  /// Seconds spent travelling: stops and standing still are left out.
  late final double movingSeconds;

  RouteTrack(this.points, this.times, this.sos)
      : assert(points.length == times.length && points.length == sos.length) {
    _measure();
  }

  /// Reads `[[lat, lng, epoch, sos], ...]` from the server.
  factory RouteTrack.fromServer(List rows) => RouteTrack(
        [
          for (final r in rows)
            LatLng((r[0] as num).toDouble(), (r[1] as num).toDouble()),
        ],
        [for (final r in rows) (r[2] as num).toDouble()],
        [for (final r in rows) r[3] == true],
      );

  /// A step shorter than this is GPS wobble, not travel. The recorder stores a
  /// point every minute even when the phone lies still.
  static const minStepMetres = 10.0;

  /// Slower than this (1.8 km/h) is waiting, not travelling.
  static const minMovingSpeed = 0.5;

  // ponytail: no speed limit for GPS jumps; the recorder already drops fixes
  // worse than 100 m. Add a limit here if wild routes show up.
  void _measure() {
    var total = 0.0, moving = 0.0, anchor = 0;
    for (var i = 0; i < points.length; i++) {
      final step = GeolocatorPlatform.instance.distanceBetween(
        points[anchor].latitude,
        points[anchor].longitude,
        points[i].latitude,
        points[i].longitude,
      );
      // Measured from the last counted point, so slow real movement adds up.
      if (step >= minStepMetres) {
        // After a stop only the last hop was travel, not the whole wait.
        for (final from in {anchor, i - 1}) {
          final seconds = times[i] - times[from];
          if (seconds > 0 && step / seconds >= minMovingSpeed) {
            moving += seconds;
            break;
          }
        }
        total += step;
        anchor = i;
      }
      metres.add(total);
    }
    movingSeconds = moving;
  }

  /// Metres per second while travelling. Null when there is too little
  /// movement for an honest number.
  double? get averageSpeed => movingSeconds >= 60 && metres.last >= 100
      ? metres.last / movingSeconds
      : null;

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

/// `850 m`, `1.1 km`, `12.3 km`, `120 km`.
String formatDistance(double metres) {
  if (metres < 999.5) return '${metres.round()} m';
  final km = metres / 1000;
  return '${km.toStringAsFixed(km < 99.95 ? 1 : 0)} km';
}

/// `1h 5m`. Seconds are cut off, a negative time is zero.
String formatDuration(double seconds) {
  final minutes = seconds <= 0 ? 0 : seconds ~/ 60;
  return '${minutes ~/ 60}h ${minutes % 60}m';
}

/// `4.2 km/h`, `54 km/h`, from metres per second.
String formatSpeed(double metresPerSecond) {
  final kmh = metresPerSecond * 3.6;
  return '${kmh.toStringAsFixed(kmh < 9.95 ? 1 : 0)} km/h';
}
