import 'dart:math' as math;

import 'geo.dart';

/// A position on a path with the direction of travel.
class PathPosition {
  /// Creates a [PathPosition].
  const new(this.point, this.bearing)
    : assert(bearing >= 0, 'bearing is not negative'),
      assert(bearing < degreesPerTurn, 'bearing is in range');

  /// Where on the path.
  final GeoPoint point;

  /// Direction of travel in degrees from north.
  final double bearing;
}

/// A line through points with distances measured along it.
class GeoPath {
  /// Creates a [GeoPath].
  new(this.points)
    : assert(points.length > 1, 'a path has two points or more'),
      _cumulative = _measure(points);

  /// Points of the line.
  final List<GeoPoint> points;
  final List<double> _cumulative;

  /// Length in metres.
  double get length => _cumulative.last;

  static List<double> _measure(List<GeoPoint> points) {
    final result = <double>[0];
    for (var i = 1; i < points.length; i++) {
      result.add(result[i - 1] + distanceMetres(points[i - 1], points[i]));
    }
    assert(result.length == points.length, 'one distance for each point');
    assert(result.last >= 0, 'distances only grow');
    return result;
  }

  /// The position [metres] from the start, clamped to the path.
  PathPosition positionAt(double metres) {
    assert(!metres.isNaN, 'metres is a number');
    final double target = metres.clamp(0, length).toDouble();
    final int index = _segmentAt(target);
    final GeoPoint from = points[index];
    final GeoPoint to = points[index + 1];
    final double span = _cumulative[index + 1] - _cumulative[index];
    final double fraction = span == 0
        ? 0.0
        : (target - _cumulative[index]) / span;
    assert(fraction >= 0 && fraction <= 1, 'inside the segment');
    return PathPosition(
      interpolate(from, to, fraction),
      bearingDegrees(from, to),
    );
  }

  static const int _halves = 2;

  int _segmentAt(double metres) {
    assert(metres >= 0, 'a distance');
    var low = 0;
    int high = points.length - 1;
    for (var step = 0; step < points.length && high - low > 1; step++) {
      final int middle = (low + high) ~/ _halves;
      if (_cumulative[middle] <= metres) {
        low = middle;
      } else {
        high = middle;
      }
    }
    assert(low >= 0 && low < points.length - 1, 'a segment index');
    return low;
  }

  /// How far along the path the place closest to [point] is, from [after] on.
  double distanceAlong(GeoPoint point, {double after = 0}) {
    assert(after >= 0, 'a distance is never negative');
    double best = double.infinity;
    double along = after.clamp(0, length).toDouble();
    for (int i = _segmentAt(along); i < points.length - 1; i++) {
      final double fraction = _project(point, points[i], points[i + 1]);
      final GeoPoint candidate = interpolate(
        points[i],
        points[i + 1],
        fraction,
      );
      final double gap = distanceMetres(point, candidate);
      final double at =
          _cumulative[i] + (_cumulative[i + 1] - _cumulative[i]) * fraction;
      if (gap < best && at >= after) {
        best = gap;
        along = at;
      }
    }
    assert(along >= 0 && along <= length, 'on the path');
    return along;
  }

  static double _project(GeoPoint p, GeoPoint a, GeoPoint b) {
    final double scale = math.cos(toRadians(a.latitude));
    final double bx = (b.longitude - a.longitude) * scale;
    final double by = b.latitude - a.latitude;
    final double px = (p.longitude - a.longitude) * scale;
    final double py = p.latitude - a.latitude;
    final double squared = bx * bx + by * by;
    assert(squared >= 0, 'a squared length');
    if (squared == 0) {
      return 0;
    }
    final double fraction = ((px * bx + py * by) / squared)
        .clamp(0, 1)
        .toDouble();
    assert(fraction >= 0 && fraction <= 1, 'clamped to the segment');
    return fraction;
  }
}
