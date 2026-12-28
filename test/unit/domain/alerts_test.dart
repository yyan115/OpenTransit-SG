import 'package:opentransit_sg/domain/alerts.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/schedule.dart';
import 'package:opentransit_sg/domain/transit.dart';
import 'package:test/test.dart';

import '../../support/sample.dart';

const Duration _lead = Duration(minutes: 3);
const Duration _walk = Duration(minutes: 4);
const Duration _two = Duration(minutes: 2);
const Duration _four = Duration(minutes: 4, seconds: 30);
const Duration _ten = Duration(minutes: 10);
const Duration _past = Duration(minutes: -1);
const double _hundred = 100;
const int _walkSeconds = 100;
const int _lateEvening = 22;
const int _latest = 23;
const int _lastThirty = 30;
const int _early = 4;
const int _noService = 1;
const int _alight = 3;
const int _beforeLast = 2;

ArrivalBoard _board(List<Duration> waits) =>
    boardOf(stopB, [for (final wait in waits) arrivalIn(wait)]);

void main() {
  test('[ALERT-2] walking takes longer than the straight line', () {
    expect(walkTime(_hundred), const Duration(seconds: _walkSeconds));
    expect(walkTime(0), Duration.zero);
  });

  test('[ALERT-1] the alert fires when the next bus is near', () {
    expect(busDue(_board([_two]), '1', _lead, monday), isNotNull);
    expect(busDue(_board([_ten]), '1', _lead, monday), isNull);
    expect(busDue(_board([_past, _two]), '1', _lead, monday), isNotNull);
    expect(busDue(_board([]), '1', _lead, monday), isNull);
  });

  test('[ALERT-2] a bus that cannot be caught is skipped', () {
    expect(leaveFor(_board([_two, _four]), '1', _walk, monday), isNotNull);
    expect(leaveFor(_board([_ten]), '1', _walk, monday), isNull);
    expect(leaveFor(_board([_two]), '1', _walk, monday), isNull);
  });

  test('[ALERT-3] a reminder comes before the last bus', () {
    final WeekHours week = hoursAt(0);
    final evening = DateTime(
      year,
      december,
      mondayDay,
      _lateEvening,
    );
    expect(
      lastBusReminder(week, evening),
      DateTime(
        year,
        december,
        mondayDay,
        _latest,
        _lastThirty,
      ).subtract(lastBusNotice),
    );
    expect(lastBusReminder(null, evening), isNull);
    final tooLate = DateTime(
      year,
      december,
      mondayDay,
      _latest,
      _lastThirty,
    );
    expect(lastBusReminder(week, tooLate), isNull);
    final beforeFirst = DateTime(year, december, mondayDay, _early);
    expect(lastBusReminder(week, beforeFirst), isNotNull);
    expect(lastBusReminder(const WeekHours(null, null, null), monday), isNull);
    expect(_noService, 1);
  });

  group('a ride', () {
    final TransitNetwork network = sampleNetwork();
    final ServicePattern pattern = network.patterns.first;

    test('[TRIP-2] tells the next stop and arrival once', () {
      final ride = RideTracker(network, pattern, 0, _alight);
      expect(ride.state, RideState.waiting);
      expect(ride.alightCode, stopD);
      expect(ride.update(pointAt(0)), isNull);
      expect(ride.update(pointAt(1)), RideState.riding);
      expect(ride.update(pointAt(_beforeLast)), RideState.nextStop);
      expect(ride.stopsLeft, 1);
      expect(ride.update(pointAt(_beforeLast)), isNull);
      expect(ride.update(pointAt(1)), isNull);
      expect(ride.update(pointAt(_alight)), RideState.arrived);
    });

    test('[TRIP-2] a one stop ride ends at arrival', () {
      final ride = RideTracker(network, pattern, 0, 1);
      expect(ride.update(pointAt(0)), isNull);
      expect(ride.update(pointAt(1)), RideState.arrived);
    });

    test('[TRIP-2] positions away from stops change nothing', () {
      final ride = RideTracker(network, pattern, 0, _alight);
      expect(ride.update(const GeoPoint(0, 0)), isNull);
      final unknown = ServicePattern('7', 1, const [
        RouteStop(stopA),
        RouteStop('99999'),
        RouteStop(stopB),
      ]);
      final lost = RideTracker(network, unknown, 0, _beforeLast);
      expect(lost.update(pointAt(1)), RideState.arrived);
    });
  });
}
