import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/domain/alert_request.dart';
import 'package:opentransit_sg/domain/alert_session.dart';
import 'package:opentransit_sg/domain/alerts.dart';
import 'package:opentransit_sg/domain/backup.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/journey.dart';
import 'package:opentransit_sg/domain/json.dart';
import 'package:opentransit_sg/domain/planner.dart';
import 'package:opentransit_sg/domain/search.dart';
import 'package:opentransit_sg/domain/transit.dart';

import '../../support/fakes.dart';
import '../../support/sample.dart';

const int _longestRequest = 1000;
const int _longestBackup = 100000;
const int _deepest = 32;
const int _twice = 2;
const int _checks = 180;
const int _busEvery = 20;
const int _rideEvery = 10;
const int _rideChecks = 1080;

/// Longitude steps of the sample town, 400 m each.
const int _end = 3;
const int _nine = 9;
const int _many = 31;
const int _limit = 30;
const int _stopsPerEnd = 8;
const int _journeys = 6;
const int _routes = 7;

/// Degrees north of the start, which are about 600.5 m and 599 m.
const double _pastRadius = 0.0054006;
const double _insideRadius = 0.005387;

const double _oneStop = 250;
const double _oneChange = 1500;
const int _ridden = 2;

/// Service names in the order a rider expects.
const List<String> _inOrder = ['2', '2A', '10', '10A', '#1', 'CT8', 'NR1'];

String _nested(int depth) => '${'[' * depth}${']' * depth}';

GeoPoint _north(double degrees) =>
    GeoPoint(baseLatitude + degrees, baseLongitude);

TransitNetwork _line(List<BusStop> stops, List<ServicePattern> patterns) =>
    TransitNetwork(stops, patterns);

void main() {
  test('[DATA-4] brackets count only outside of text', () {
    expect(tryDecodeJson(_nested(_deepest)), isNotNull);
    expect(tryDecodeJson(_nested(_deepest + 1)), isNull);
    final String inText = jsonEncode(['"${'[' * _deepest * _twice}']);
    expect(tryDecodeJson(inText), isNotNull);
    expect(tryDecodeJson('["",${_nested(_deepest)}]'), isNull);
    expect(tryDecodeJson('[[],${_nested(_deepest)}]'), isNull);
    expect(tryDecodeJson('["a",${_nested(_deepest)}]'), isNull);
    final String odd = jsonEncode(['"${'[' * (_deepest * _twice - 1)}']);
    expect(tryDecodeJson(odd), isNotNull);
    expect(tryDecodeJson('["\\\\",${_nested(_deepest)}]'), isNull);
  });

  test('[ALERT-1] a request is read up to its longest length', () {
    final String request = const ArrivalRequest(stopA, '1', _end).encode();
    expect(
      AlertRequest.decode(request.padRight(_longestRequest)),
      isA<ArrivalRequest>(),
    );
    expect(AlertRequest.decode(request.padRight(_longestRequest + 1)), isNull);
  });

  test('[TRIP-2] a ride ends after the stop where it starts', () {
    AlertRequest? ride(List<int> stops) => AlertRequest.decode(
      jsonEncode({
        'type': 'ride',
        'service': '1',
        'number': 1,
        'extra': stops,
      }),
    );
    expect(ride([1, 1]), isNull);
    expect(ride([1, 0]), isNull);
    expect(ride([-1, 1]), isNull);
    expect(ride([0, 1]), isA<RideRequest>());
  });

  test('[EXTRA-3] a backup is read up to its longest length', () {
    const backup =
        '{"version":1,"favourites":[{"stop":"1","group":"morning"}]}';
    final Backup? read = decodeBackup(backup.padRight(_longestBackup));
    expect(read?.favourites.entries.single.group, FavouriteGroup.morning);
    expect(decodeBackup(backup.padRight(_longestBackup + 1)), isNull);
  });

  test('[ALERT-1] a watch asks every twenty seconds for an hour', () async {
    final waits = <Duration>[];
    final arrivals = FakeArrivals((stop) => boardOf(stop, const []));
    final watch = BusWatch(
      arrivals,
      clock: fixedClock,
      wait: (duration) async => waits.add(duration),
    );
    final List<BusEvent> events = await watch
        .near(const ArrivalRequest(stopA, '1', _end))
        .toList();
    expect(events.last, isA<BusGaveUp>());
    expect(arrivals.asked.length, _checks);
    expect(waits.toSet(), {const Duration(seconds: _busEvery)});
    expect(waits.length, _checks);
  });

  test('[TRIP-2] a ride looks every ten seconds', () async {
    final waits = <Duration>[];
    final ServicePattern pattern = sampleNetwork().patterns.first;
    final watch = RideWatch(
      RideTracker(sampleNetwork(), pattern, 0, _end),
      FakeLocation([pointAt(_end)]),
      wait: (duration) async => waits.add(duration),
    );
    final List<RideEvent> events = await watch.follow().toList();
    expect(events.single, isA<Arrived>());
    expect(waits, isEmpty);
    final slow = RideWatch(
      RideTracker(sampleNetwork(), pattern, 0, _end),
      FakeLocation([pointAt(1), pointAt(_end)]),
      wait: (duration) async => waits.add(duration),
    );
    await slow.follow().toList();
    expect(waits, [const Duration(seconds: _rideEvery)]);
  });

  test('[HOME-1] services sort by number and then by letter', () {
    expect([..._inOrder.reversed]..sort(compareServices), _inOrder);
    expect(compareServices('CT8', '#1'), isPositive);
    expect(compareServices('#1', 'CT8'), isNegative);
    expect(compareServices('#1', '5'), isPositive);
    expect(compareServices('5', '#1'), isNegative);
    expect(compareServices('10', '10A'), isNegative);
  });

  test('[SEARCH-1] names that start with the text come first', () {
    final TransitNetwork network = _line(
      [
        BusStop('1', 'Old Mall', 'A Road', pointAt(0)),
        BusStop('2', 'Mall Gate', 'B Road', pointAt(1)),
      ],
      [
        patternOf('5', ['1', '2']),
      ],
    );
    expect(
      [
        for (final r in Search(network).find('mall'))
          (r as StopResult).stop.code,
      ],
      ['2', '1'],
    );
  });

  test('[SEARCH-1] thirty results at most', () {
    final stops = <BusStop>[
      for (var i = 0; i < _many; i++) stopAt('x$i', i),
    ];
    final TransitNetwork network = _line(stops, [
      patternOf('5', [stops.first.code, stops.last.code]),
    ]);
    expect(Search(network).find('stop').length, _limit);
  });

  test('[TRIP-1] a trip of one stop is found', () {
    final Journey journey = JourneyPlanner(
      _line(
        [stopAt(stopA, 0), stopAt(stopB, _ridden * _end)],
        [
          patternOf('5', [stopA, stopB]),
        ],
      ),
    ).plan(pointAt(0), pointAt(_ridden * _end)).single;
    expect(journey.stopCount, 1);
    expect(journey.walkMetres, 0);
    expect(JourneyPlanner.cost(journey), _oneStop);
  });

  test('[TRIP-1] a change costs as much as six stops', () {
    final ServicePattern first = patternOf('5', [stopA, stopB]);
    final ServicePattern second = patternOf('6', [stopB, stopC]);
    final journey = Journey([Leg(first, 0, 1), Leg(second, 0, 1)], 0);
    expect(JourneyPlanner.cost(journey), _ridden * _oneStop + _oneChange);
    expect(journey.timetableMinutes, _twice * minutesBetweenStops);
  });

  test('[TRIP-1] a change can be to the first stop of a route', () {
    final TransitNetwork network = _line(
      [
        stopAt(stopA, 0),
        stopAt(stopB, _nine),
        stopAt(stopC, _nine + _nine),
      ],
      [
        patternOf('5', [stopA, stopB]),
        patternOf('6', [stopB, stopC]),
        patternOf('5', [stopB, stopC], direction: _ridden),
      ],
    );
    final List<Journey> found = JourneyPlanner(network).plan(
      pointAt(0),
      pointAt(_nine + _nine),
    );
    expect([for (final j in found) j.key], ['5>6']);
  });

  test('[TRIP-1] of two ways by one service the cheaper is offered', () {
    final TransitNetwork network = _line(
      [stopAt(stopA, 0), stopAt(stopB, 1), stopAt(stopC, _nine)],
      [
        patternOf('5', [stopA, stopB, stopC]),
      ],
    );
    final Journey journey = JourneyPlanner(network)
        .plan(pointAt(0), pointAt(_nine))
        .single;
    expect(journey.legs.single.boardCode, stopA);
    expect(journey.stopCount, _ridden);
  });

  test('[TRIP-1] a cheaper way found later replaces the first', () {
    final List<String> codes = [stopA, for (var i = 0; i < _many; i++) 'x$i'];
    final network = TransitNetwork(
      [
        stopAt(stopA, 0),
        for (var i = 0; i < _many; i++) stopAt('x$i', _nine + i, north: _nine),
        stopAt(stopB, 1),
        stopAt(stopC, _nine),
      ],
      [
        patternOf('5', [...codes, stopB, stopC]),
      ],
    );
    final Journey journey = JourneyPlanner(network)
        .plan(pointAt(0), pointAt(_nine))
        .single;
    expect(journey.legs.single.boardCode, stopB);
  });

  test('[TRIP-1] a leg counts the stops between its ends', () {
    final ServicePattern pattern = patternOf('5', [stopA, stopB, stopC, stopD]);
    expect(Leg(pattern, 1, _end).stopCount, _ridden);
  });

  test(
    '[TRIP-2] a ride without a position is given up after a while',
    () async {
      final watch = RideWatch(
        RideTracker(sampleNetwork(), sampleNetwork().patterns.first, 0, _end),
        FakeLocation(),
        wait: (duration) async {},
      );
      final List<RideEvent> events = await watch.follow().toList();
      expect(events.last, isA<RideGaveUp>());
      expect(events, hasLength(_rideChecks + 1));
    },
  );

  test('[TRIP-1] stops further than 600 m are not walked to', () {
    BusStop stop(String code, double degrees) =>
        BusStop(code, code, '', _north(degrees));
    final goal = BusStop('z', 'z', '', pointAt(_nine));
    List<Journey> from(double degrees) => JourneyPlanner(
      _line(
        [stop('a', degrees), goal],
        [
          patternOf('5', ['a', 'z']),
        ],
      ),
    ).plan(_north(0), pointAt(_nine));
    expect(from(_insideRadius), hasLength(1));
    expect(from(_pastRadius), isEmpty);
  });

  test('[TRIP-1] the eight nearest stops and six trips are used', () {
    final goal = BusStop('z', 'z', '', pointAt(_nine));
    final stops = <BusStop>[
      for (var i = 0; i <= _stopsPerEnd; i++)
        BusStop('n$i', 'n$i', '', _north(_insideRadius * i / _nine)),
    ];
    final TransitNetwork ninthOnly = _line(
      [...stops, goal],
      [
        patternOf('5', [stops.last.code, 'z']),
        for (final s in stops.take(_stopsPerEnd))
          patternOf('9${s.code}', [s.code, stops.first.code]),
      ],
    );
    expect(
      JourneyPlanner(ninthOnly)
          .plan(_north(0), pointAt(_nine))
          .where((j) => j.legs.length == 1),
      isEmpty,
    );
    final TransitNetwork manyRoutes = _line(
      [stops.first, goal],
      [
        for (var i = 0; i < _routes; i++)
          patternOf('$i', [stops.first.code, 'z']),
      ],
    );
    expect(
      JourneyPlanner(manyRoutes).plan(_north(0), pointAt(_nine)),
      hasLength(_journeys),
    );
  });
}
