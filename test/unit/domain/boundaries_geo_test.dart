import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/domain/alerts.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/geo_path.dart';
import 'package:opentransit_sg/domain/tracking.dart';
import 'package:opentransit_sg/domain/transit.dart';

import '../../support/sample.dart';

/// Metres for one degree on the equator, on a sphere of the mean radius.
const double _degreeMetres = 111195;
const double _tolerance = 1;
const double _fine = 0.01;

const GeoPoint _origin = GeoPoint(0, 0);
const GeoPoint _oneEast = GeoPoint(0, 1);
const GeoPoint _oneWest = GeoPoint(0, -1);
const GeoPoint _middle = GeoPoint(45, 45);
const GeoPoint _north45 = GeoPoint(45, 0);
const GeoPoint _north45East = GeoPoint(45, 90);
const double _toMiddle = 35.2644;
const double _greatCircle = 54.7356;
const double _west = 270;
const double _east = 90;
const double _north = 0;

/// A slanted road far north, where a degree of longitude is short.
const GeoPoint _low = GeoPoint(60, 0);
const GeoPoint _high = GeoPoint(61, 2);
const GeoPoint _beside = GeoPoint(60, 1);
const double _share = 0.25;

const double _step = 1000;
const double _latitude = 1.3;
const double _longitude = 103.8;
const GeoPoint _here = GeoPoint(_latitude, _longitude);
const double _northEast = 45;

const double _justFar = 700.5;
const double _justMoved = 8.5;
const double _barely = 120.5;
const double _half = 0.5;
const Duration _second = Duration(seconds: 1);
const int _third = 3;
const int _two = 2;
const int _many = 20;

/// A road that runs twice as far east as north, at the latitude of halves.
const GeoPoint _far = GeoPoint(62, 4);
const GeoPoint _offRoad = GeoPoint(61, 4);
const double _threeQuarters = 0.75;

/// The distance to a point a quarter of the way round the earth.
const GeoPoint _quarter = GeoPoint(60, 90);
const double _quarterMetres = 10007557;
const double _wide = 100;

GeoPoint _away(double metres, [double bearing = _east]) =>
    offset(_here, metres, bearing);

List<TrackedBus> _update(VehicleTracker tracker, List<GeoPoint> positions) =>
    tracker.update(
      boardOf(stopA, [
        for (final position in positions)
          arrivalIn(_second, position: position),
      ]),
    );

void main() {
  test('[MAP-2] a degree on the equator has its length', () {
    expect(
      distanceMetres(_origin, _oneEast),
      closeTo(_degreeMetres, _tolerance),
    );
  });

  test('[MAP-3] bearings turn clockwise from north', () {
    expect(bearingDegrees(_origin, _oneWest), closeTo(_west, _fine));
    expect(bearingDegrees(_origin, _middle), closeTo(_toMiddle, _fine));
    expect(
      bearingDegrees(_north45, _north45East),
      closeTo(_greatCircle, _fine),
    );
  });

  test('[MAP-2] a point a way off lies that far in that direction', () {
    final GeoPoint there = _away(_step, _northEast);
    expect(distanceMetres(_here, there), closeTo(_step, _tolerance));
    expect(bearingDegrees(_here, there), closeTo(_northEast, _fine));
  });

  test('[MAP-2] a place beside a road is measured to scale', () {
    final road = GeoPath(const [_low, _high]);
    expect(
      road.distanceAlong(_beside),
      closeTo(road.length * _share, _step),
    );
  });

  test('[MAP-2] a road may repeat a point and turn a corner', () {
    final GeoPoint corner = _away(_step);
    final road = GeoPath([_here, _here, corner, offset(corner, _step, _north)]);
    expect(road.positionAt(0).point, _here);
    expect(road.distanceAlong(_here), 0);
    final double turn = distanceMetres(_here, corner);
    expect(road.positionAt(turn).bearing, closeTo(_north, _fine));
  });

  test('[MAP-2] a bus keeps its number until it jumps too far', () {
    final tracker = VehicleTracker();
    final TrackedBus first = _update(tracker, [_here]).single;
    expect(first.id, 0);
    expect(first.bearing, 0);
    expect(_update(tracker, [_away(_justFar)]).single.id, isNot(first.id));
  });

  test('[MAP-2] a bus turns only when it has moved', () {
    final tracker = VehicleTracker();
    final int id = _update(tracker, [_here]).single.id;
    final TrackedBus moved = _update(tracker, [_away(_justMoved)]).single;
    expect(moved.id, id);
    expect(moved.bearing, closeTo(_east, _fine));
  });

  test('[MAP-2] two buses never share a number', () {
    final tracker = VehicleTracker();
    final List<TrackedBus> _ = _update(tracker, [_here]);
    final List<TrackedBus> both = _update(tracker, [
      _away(_justMoved),
      _away(_justMoved),
    ]);
    expect({for (final bus in both) bus.id}.length, _two);
  });

  test('[MAP-2] a bus to another end is another bus', () {
    final tracker = VehicleTracker();
    final int id = _update(tracker, [_here]).single.id;
    final List<TrackedBus> next = tracker.update(
      boardOf(stopA, [arrivalIn(_second, position: _here, service: '9')]),
    );
    expect(next.single.id, isNot(id));
  });

  test('[MAP-2] a move without time is already over', () {
    final motion = Motion(_here, _away(_step), Duration.zero);
    expect(motion.at(Duration.zero).point, _away(_step));
  });

  test('[MAP-2] a bus is halfway along the road after half the time', () {
    final road = GeoPath([_here, _away(_step * _third)]);
    final motion = Motion(
      _away(_step),
      _away(_step * _third),
      _second,
      path: road,
    );
    expect(
      distanceMetres(motion.at(_second * _half).point, _away(_step * _two)),
      lessThan(_tolerance),
    );
  });

  test('[MAP-2] a long road is measured to any of its parts', () {
    final road = GeoPath([
      for (var i = 0; i < _many; i++) _away(_step * i),
      offset(_away(_step * (_many - 1)), _step, _north),
    ]);
    final double turn = road.length - _step;
    expect(road.positionAt(turn - 1).bearing, closeTo(_east, _fine));
    expect(road.positionAt(turn + 1).bearing, closeTo(_north, _fine));
    expect(
      distanceMetres(
        road.positionAt(_step * _third).point,
        _away(_step * _third),
      ),
      lessThan(_tolerance),
    );
  });

  test('[MAP-2] a place off both axes of a road is measured', () {
    final road = GeoPath(const [_low, _far]);
    expect(
      road.distanceAlong(_offRoad),
      closeTo(road.length * _threeQuarters, _step),
    );
  });

  test('[MAP-2] a long way over the globe is measured', () {
    expect(distanceMetres(_origin, _quarter), closeTo(_quarterMetres, _wide));
  });

  test('[TRIP-2] a ride of one stop waits where it starts', () {
    final ServicePattern pattern = sampleNetwork().patterns.first;
    final ride = RideTracker(sampleNetwork(), pattern, _two, _third);
    expect(ride.update(pointAt(_two)), isNull);
    expect(ride.state, RideState.waiting);
  });

  test('[TRIP-2] a stop counts only from close by', () {
    final ServicePattern pattern = sampleNetwork().patterns.first;
    final ride = RideTracker(sampleNetwork(), pattern, 0, _third);
    expect(ride.update(offset(pointAt(_two), _barely, _north)), isNull);
    expect(ride.stopsLeft, _third);
  });

  test('[TRIP-2] the ride never goes back a stop', () {
    final ServicePattern pattern = sampleNetwork().patterns.first;
    final ride = RideTracker(sampleNetwork(), pattern, 0, _third);
    expect(ride.update(pointAt(_two)), RideState.nextStop);
    expect(ride.update(pointAt(1)), isNull);
    expect(ride.stopsLeft, 1);
  });
}
