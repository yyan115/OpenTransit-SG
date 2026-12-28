import 'dart:math' as math;

import 'package:meta/meta.dart';

/// Mean radius of the earth.
const double earthRadiusMetres = 6371008.8;

/// Latitude of a pole.
const double maxLatitude = 90;

/// Longest longitude.
const double maxLongitude = 180;

/// A full turn.
const double degreesPerTurn = 360;
const double _halfTurn = 180;

/// A WGS 84 position.
@immutable
class GeoPoint {
  /// Creates a [GeoPoint].
  const new(this.latitude, this.longitude)
    : assert(
        latitude >= -maxLatitude && latitude <= maxLatitude,
        'latitude is in range',
      ),
      assert(
        longitude >= -maxLongitude && longitude <= maxLongitude,
        'longitude is in range',
      );

  /// Degrees north.
  final double latitude;

  /// Degrees east.
  final double longitude;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'GeoPoint($latitude, $longitude)';
}

/// Degrees as radians.
double toRadians(double degrees) => degrees * math.pi / _halfTurn;

/// Great circle distance.
double distanceMetres(GeoPoint a, GeoPoint b) {
  final double dLat = toRadians(b.latitude - a.latitude);
  final double dLon = toRadians(b.longitude - a.longitude);
  final double h =
      _square(math.sin(dLat / _half)) +
      math.cos(toRadians(a.latitude)) *
          math.cos(toRadians(b.latitude)) *
          _square(math.sin(dLon / _half));
  assert(h >= 0, 'haversine is never negative');
  final double result =
      _half * earthRadiusMetres * math.asin(math.min(1, math.sqrt(h)));
  assert(result >= 0, 'a distance is never negative');
  return result;
}

const double _half = 2;

double _square(double value) => value * value;

/// Initial compass bearing from [a] to [b] in degrees from north.
double bearingDegrees(GeoPoint a, GeoPoint b) {
  final double lat1 = toRadians(a.latitude);
  final double lat2 = toRadians(b.latitude);
  final double dLon = toRadians(b.longitude - a.longitude);
  final double y = math.sin(dLon) * math.cos(lat2);
  final double x =
      math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
  final double degrees = math.atan2(y, x) * _halfTurn / math.pi;
  assert(degrees.abs() <= _halfTurn, 'atan2 stays within half a turn');

  // The remainder is never negative, so this turns a westward angle round.
  final double bearing = degrees % degreesPerTurn;
  assert(bearing >= 0 && bearing < degreesPerTurn, 'bearing is normalised');
  return bearing;
}

/// The point a [fraction] of the way from [a] to [b].
GeoPoint interpolate(GeoPoint a, GeoPoint b, double fraction) {
  assert(!fraction.isNaN, 'fraction is a number');
  final double t = fraction.clamp(0, 1).toDouble();
  assert(t >= 0 && t <= 1, 'clamped');
  return GeoPoint(
    a.latitude + (b.latitude - a.latitude) * t,
    a.longitude + (b.longitude - a.longitude) * t,
  );
}

/// The point [metres] away from [origin] on a compass [bearing].
GeoPoint offset(GeoPoint origin, double metres, double bearing) {
  assert(metres.abs() < earthRadiusMetres, 'short offsets only');
  assert(!bearing.isNaN, 'bearing is a number');
  final double angular = metres / earthRadiusMetres;
  final double north = angular * math.cos(toRadians(bearing));
  final double east =
      angular *
      math.sin(toRadians(bearing)) /
      math.cos(toRadians(origin.latitude));
  return GeoPoint(
    origin.latitude + north * _halfTurn / math.pi,
    origin.longitude + east * _halfTurn / math.pi,
  );
}
