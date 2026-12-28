import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/geo_path.dart';
import 'package:opentransit_sg/domain/tracking.dart';
import 'package:test/test.dart';

import '../../support/sample.dart';

const Duration _soon = Duration(minutes: 2);
const Duration _later = Duration(minutes: 9);
const Duration _update = Duration(seconds: 20);
const Duration _halfway = Duration(seconds: 10);
const int _farStep = 3;
const double _east = 90;
const double _tolerance = 5;
const double _halfStepMetres = 200;

ArrivalBoard _board(List<(GeoPoint?, String)> buses) => boardOf(stopD, [
  for (final (at, service) in buses)
    arrivalIn(_soon, service: service, position: at),
]);

void main() {
  test('[MAP-2] a bus keeps its number between updates', () {
    final tracker = VehicleTracker();
    final TrackedBus first = tracker.update(_board([(pointAt(0), '1')])).single;
    final TrackedBus moved = tracker.update(_board([(pointAt(1), '1')])).single;
    expect(moved.id, first.id);
    expect(moved.bearing, closeTo(_east, _tolerance));
    expect(moved.service, '1');
    final TrackedBus still = tracker.update(_board([(pointAt(1), '1')])).single;
    expect(still.bearing, moved.bearing);
    expect(tracker.buses.single.id, first.id);
  });

  test('[MAP-2] another service or a far jump is a new bus', () {
    final tracker = VehicleTracker();
    final int first = tracker.update(_board([(pointAt(0), '1')])).single.id;
    final int other = tracker.update(_board([(pointAt(0), '2')])).single.id;
    expect(other, isNot(first));
    final int far = tracker
        .update(_board([(pointAt(_farStep), '2')]))
        .single
        .id;
    expect(far, isNot(other));
  });

  test('[MAP-2] the closest of two buses is matched', () {
    final tracker = VehicleTracker();
    final List<TrackedBus> both = tracker.update(
      boardOf(stopD, [
        arrivalIn(_soon, position: pointAt(0)),
        arrivalIn(_later, position: pointAt(1)),
      ]),
    );
    final List<TrackedBus> next = tracker.update(
      boardOf(stopD, [
        arrivalIn(_soon, position: pointAt(1)),
        arrivalIn(_later, position: pointAt(0)),
      ]),
    );
    expect(next.first.id, both.last.id);
    expect(next.last.id, both.first.id);
  });

  test('[MAP-2] buses without a position are not drawn', () {
    expect(VehicleTracker().update(_board([(null, '1')])), isEmpty);
  });

  test('[MAP-2] movement follows the road', () {
    final road = GeoPath([
      pointAt(0),
      pointAt(1),
      pointAt(1, north: 1),
    ]);
    final motion = Motion(
      pointAt(0),
      pointAt(1, north: 1),
      _update,
      path: road,
    );
    final PathPosition half = motion.at(_halfway);
    expect(
      distanceMetres(half.point, pointAt(1)),
      lessThan(_halfStepMetres),
    );
    expect(motion.at(_update * _farStep).point, pointAt(1, north: 1));
  });

  test('[MAP-2] movement without a road is a straight line', () {
    final straight = Motion(pointAt(0), pointAt(1), _update);
    expect(straight.at(Duration.zero).point, pointAt(0));
    expect(
      Motion(pointAt(0), pointAt(1), Duration.zero).at(_halfway).point,
      pointAt(1),
    );
    final road = GeoPath([pointAt(0), pointAt(1)]);
    final backwards = Motion(
      pointAt(1),
      pointAt(0),
      _update,
      path: road,
    );
    expect(backwards.at(_update).point, pointAt(0));
  });
}
