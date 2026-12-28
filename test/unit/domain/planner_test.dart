import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/journey.dart';
import 'package:opentransit_sg/domain/planner.dart';
import 'package:opentransit_sg/domain/transit.dart';
import 'package:test/test.dart';

import '../../support/sample.dart';

const int _threeStops = 3;
const int _farStep = 40;
const int _walkStep = 2;

void main() {
  final TransitNetwork network = sampleNetwork();
  final planner = JourneyPlanner(network);

  test('[TRIP-1] a direct trip is offered first', () {
    final List<Journey> trips = planner.plan(pointAt(0), pointAt(_threeStops));
    final Journey best = trips.first;
    expect(best.transfers, 0);
    expect(best.legs.single.service, '1');
    expect(best.legs.single.boardCode, stopA);
    expect(best.timetableMinutes, isNotNull);
    expect(best.key, '1');
  });

  test('[TRIP-1] one change reaches a stop of another service', () {
    final List<Journey> trips = planner.plan(
      pointAt(0),
      pointAt(_threeStops, north: _walkStep),
    );
    final Journey change = trips.firstWhere((j) => j.transfers == 1);
    expect([for (final leg in change.legs) leg.service], ['1', '2']);
    expect(change.legs.first.alightCode, change.legs.last.boardCode);
    expect(change.stopCount, greaterThan(1));
    expect(change.key, '1>2');
  });

  test('[TRIP-1] no trip from far away', () {
    expect(planner.plan(pointAt(_farStep), pointAt(0)), isEmpty);
  });

  test('[TRIP-1] unknown timetables give no minutes', () {
    final bare = ServicePattern('9', 1, const [
      RouteStop(stopA),
      RouteStop(stopB),
    ]);
    final journey = Journey([Leg(bare, 0, 1)], 0);
    expect(journey.timetableMinutes, isNull);
    expect(JourneyPlanner.cost(journey), greaterThan(0));
  });

  test('[TRIP-1] each set of services appears once', () {
    final GeoPoint from = pointAt(0);
    final List<Journey> trips = planner.plan(from, pointAt(_threeStops));
    expect({for (final t in trips) t.key}, hasLength(trips.length));
    expect(trips.length, lessThanOrEqualTo(journeyLimit));
  });
}
