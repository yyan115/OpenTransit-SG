import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/geo_path.dart';
import 'package:test/test.dart';

import '../../support/sample.dart';

const double _stepMetres = 400;
const double _tolerance = 5;
const double _east = 90;
const double _west = 270;
const double _north = 0;
const double _half = 0.5;
const double _beyond = 2;
const double _negative = -1;
const int _steps = 3;
const double _offsetMetres = 100;
const double _fineTolerance = 0.01;

void main() {
  test('[MAP-2] distance and bearing between points', () {
    final GeoPoint a = pointAt(0);
    final GeoPoint b = pointAt(1);
    expect(distanceMetres(a, b), closeTo(_stepMetres, _tolerance));
    expect(distanceMetres(a, a), 0);
    expect(bearingDegrees(a, b), closeTo(_east, _tolerance));
    expect(bearingDegrees(b, a), closeTo(_west, _tolerance));
    expect(
      bearingDegrees(a, pointAt(0, north: 1)),
      closeTo(_north, _tolerance),
    );
  });

  test('[MAP-2] points compare and print by value', () {
    expect(pointAt(1), pointAt(1));
    expect(pointAt(1).hashCode, pointAt(1).hashCode);
    expect(pointAt(1), isNot(pointAt(0)));
    expect(pointAt(1), isNot(pointAt(1, north: 1)));
    expect('${pointAt(0)}', contains('GeoPoint'));
  });

  test('[MAP-2] interpolation stays between the ends', () {
    final GeoPoint a = pointAt(0);
    final GeoPoint b = pointAt(1);
    final GeoPoint middle = interpolate(a, b, _half);
    expect(distanceMetres(a, middle), closeTo(_stepMetres * _half, _tolerance));
    expect(interpolate(a, b, _beyond), b);
    expect(interpolate(a, b, _negative), a);
  });

  test('[MAP-3] offset moves by metres along a bearing', () {
    final GeoPoint a = pointAt(0);
    final GeoPoint moved = offset(a, _offsetMetres, _east);
    expect(distanceMetres(a, moved), closeTo(_offsetMetres, _fineTolerance));
    expect(moved.longitude, greaterThan(a.longitude));
  });

  group('a path', () {
    final path = GeoPath([
      for (var i = 0; i <= _steps; i++) pointAt(i),
    ]);

    test('[MAP-2] measures and places positions along it', () {
      expect(path.length, closeTo(_steps * _stepMetres, _tolerance));
      expect(path.positionAt(0).point, pointAt(0));
      expect(path.positionAt(path.length).point, pointAt(_steps));
      expect(path.positionAt(path.length * _beyond).point, pointAt(_steps));
      final PathPosition middle = path.positionAt(path.length * _half);
      expect(middle.bearing, closeTo(_east, _tolerance));
    });

    test('[MAP-2] finds how far along a point is', () {
      expect(path.distanceAlong(pointAt(1)), closeTo(_stepMetres, _tolerance));
      expect(
        path.distanceAlong(pointAt(1), after: _stepMetres * _beyond),
        closeTo(_stepMetres * _beyond, _tolerance),
      );
      expect(
        path.distanceAlong(pointAt(0), after: path.length * _beyond),
        closeTo(path.length, _tolerance),
      );
    });

    test('[MAP-2] survives points that repeat', () {
      final twice = GeoPath([pointAt(0), pointAt(0), pointAt(1)]);
      expect(twice.positionAt(0).point, pointAt(0));
      expect(twice.distanceAlong(pointAt(0)), 0);
    });
  });
}
