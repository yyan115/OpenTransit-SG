import 'package:opentransit_sg/domain/alert_request.dart';
import 'package:opentransit_sg/domain/alert_session.dart';
import 'package:opentransit_sg/domain/alerts.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/transit.dart';
import 'package:test/test.dart';

import '../../support/fakes.dart';
import '../../support/sample.dart';

const int _lead = 3;
const int _walk = 240;
const int _rideStops = 3;
const int _beforeLast = 2;
const int _checks = 2;
const Duration _ten = Duration(minutes: 10);
const Duration _two = Duration(minutes: 2);
const Duration _five = Duration(minutes: 4, seconds: 30);

Future<void> _noWait(Duration duration) async {}

BusWatch _watch(FakeArrivals arrivals) =>
    BusWatch(arrivals, clock: fixedClock, wait: _noWait);

void main() {
  test('[ALERT-1] watches until the bus is near', () async {
    var asked = 0;
    final arrivals = FakeArrivals(
      (stop) => boardOf(stop, [arrivalIn(asked++ == 0 ? _ten : _two)]),
    );
    final List<BusEvent> events = await _watch(
      arrivals,
    ).near(const ArrivalRequest(stopA, '1', _lead)).toList();
    expect(events, hasLength(_checks));
    expect(events.first, isA<Watching>());
    expect(events.last, isA<BusNear>());
  });

  test('[ALERT-2] watches until it is time to leave', () async {
    final arrivals = FakeArrivals(
      (stop) => boardOf(stop, [arrivalIn(_five)]),
    );
    final List<BusEvent> events = await _watch(
      arrivals,
    ).leave(const LeaveRequest(stopA, '1', _walk)).toList();
    expect(events.single, isA<LeaveNow>());
  });

  test('[DATA-2] gives up after an hour of failures', () async {
    final arrivals = FakeArrivals()..failure = const TimedOut();
    final List<BusEvent> events = await _watch(
      arrivals,
    ).near(const ArrivalRequest(stopA, '1', _lead)).toList();
    expect(events, hasLength(maxBusChecks + 1));
    expect(events.first, isA<Watching>());
    expect(events.last, isA<BusGaveUp>());
  });

  group('a ride watch', () {
    final TransitNetwork network = sampleNetwork();

    RideTracker tracker() =>
        RideTracker(network, network.patterns.first, 0, _rideStops);

    test('[TRIP-2] reports progress until arrival', () async {
      final location = FakeLocation([
        null,
        pointAt(1),
        pointAt(_beforeLast),
        pointAt(_rideStops),
      ]);
      final List<RideEvent> events = await RideWatch(
        tracker(),
        location,
        wait: _noWait,
      ).follow().toList();
      expect(events.first, isA<Riding>());
      expect(events.whereType<NextStopIsYours>(), hasLength(1));
      expect(events.last, isA<Arrived>());
    });

    test('[TRIP-2] gives up without positions', () async {
      final List<RideEvent> events = await RideWatch(
        tracker(),
        FakeLocation(),
        wait: _noWait,
      ).follow().toList();
      expect(events, hasLength(maxRideChecks + 1));
      expect(events.last, isA<RideGaveUp>());
    });
  });

  test('[ALERT-1] the pause waits', () async {
    await expectLater(pause(Duration.zero), completes);
  });
}
