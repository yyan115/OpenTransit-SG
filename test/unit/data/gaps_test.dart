import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/data/bundled_network.dart';
import 'package:opentransit_sg/data/debug_log.dart';
import 'package:opentransit_sg/data/demo_source.dart';
import 'package:opentransit_sg/data/file_store.dart';
import 'package:opentransit_sg/data/http_get.dart';
import 'package:opentransit_sg/data/lta_client.dart';
import 'package:opentransit_sg/data/lta_parser.dart';
import 'package:opentransit_sg/data/network_repository.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/geo_path.dart';
import 'package:opentransit_sg/domain/notice.dart';
import 'package:opentransit_sg/domain/transit.dart';

import '../../support/fakes.dart';
import '../../support/lta_samples.dart';
import '../../support/sample.dart';

const int _keptLines = 200;
const int _extra = 5;
const int _perService = 3;
const int _shortest = 5;
const int _longest = 13;
const int _metresPerSecond = 5;
const double _slack = 1;
const int _samples = 400;
const Duration _between = Duration(minutes: 7);
const int _unauthorised = 401;
const int _forbidden = 403;
const int _far = 5;
const int _manyStops = 60;
const Duration _hour = Duration(hours: 1);
const Duration _overADay = Duration(days: 1, seconds: 1);
const Duration _underADay = Duration(hours: 23);
const Duration _aDay = Duration(days: 1);

/// One service on a long straight road with its stop near the far end.
TransitNetwork _road() {
  final List<BusStop> stops = [stopAt('a', 0), stopAt('b', _far)];
  return TransitNetwork(stops, [
    patternOf(
      '5',
      ['a', 'b'],
      path: GeoPath([for (final s in stops) s.location]),
    ),
  ]);
}

Future<List<ArrivalBoard>> _boards(FakeNetwork network, String stop) async => [
  for (var i = 0; i < _samples; i++)
    await DemoSource(
      network,
      clock: () => monday.add(_between * i),
    ).arrivals(stop),
];

void main() {
  test('[DATA-3] demo buses come in threes with sensible gaps', () async {
    final network = FakeNetwork(value: _road());
    final Set<int> gaps = {};
    for (final ArrivalBoard board in await _boards(network, 'b')) {
      expect(board.arrivals, hasLength(_perService));
      expect(
        [for (final a in board.arrivals) a.timing.monitored],
        [true, true, false],
      );
      final List<DateTime> times = [
        for (final a in board.arrivals) a.timing.eta,
      ];
      final bool _ = gaps.add(times[1].difference(times[0]).inMinutes);
    }
    for (final gap in gaps) {
      expect(gap, inInclusiveRange(_shortest, _longest));
    }
  });

  test('[DATA-3] demo gaps run from five to thirteen minutes', () async {
    final List<BusStop> stops = [
      for (var i = 0; i < _manyStops; i++) stopAt('s$i', i),
    ];
    final network = FakeNetwork(
      value: TransitNetwork(stops, [
        patternOf('5', [for (final s in stops) s.code]),
      ]),
    );
    final source = DemoSource(network, clock: fixedClock);
    final Set<int> gaps = {};
    for (final stop in stops) {
      final List<Arrival> buses = (await source.arrivals(stop.code)).arrivals;
      final bool _ = gaps.add(
        buses[1].timing.eta.difference(buses.first.timing.eta).inMinutes,
      );
    }
    expect(gaps.reduce(min), _shortest);
    expect(gaps.reduce(max), _longest);
  });

  test('[DATA-3] demo buses differ in load, deck and access', () async {
    final network = FakeNetwork(value: _road());
    final ArrivalBoard board = await DemoSource(
      network,
      clock: fixedClock,
    ).arrivals('b');
    final List<VehicleInfo> buses = [
      for (final a in board.arrivals) a.vehicle,
    ];
    for (var i = 1; i < buses.length; i++) {
      expect(buses[i].wheelchair, isNot(buses[i - 1].wheelchair));
      expect(
        buses[i].crowd.index,
        (buses[i - 1].crowd.index + 1) % (CrowdLevel.values.length - 1),
      );
      expect(
        buses[i].deck.index,
        (buses[i - 1].deck.index + 1) % (DeckType.values.length - 1),
      );
    }
    expect(
      {for (final b in buses) b.crowd},
      isNot(
        contains(
          CrowdLevel.unknown,
        ),
      ),
    );
    expect({for (final b in buses) b.deck}, isNot(contains(DeckType.unknown)));
  });

  test('[MAP-2] a demo bus is as far back as its wait says', () async {
    final TransitNetwork town = _road();
    final network = FakeNetwork(value: town);
    final GeoPoint stop = town.stops['b']!.location;
    var placed = 0;
    for (final ArrivalBoard board in await _boards(network, 'b')) {
      for (final Arrival arrival in board.arrivals) {
        final GeoPoint? position = arrival.position;
        final int wait = arrival.timing.eta
            .difference(board.fetchedAt)
            .inSeconds;
        final double back = (wait * _metresPerSecond).toDouble();
        if (position == null) {
          expect(back, greaterThan(town.patterns.single.path!.length - _slack));
        } else {
          placed++;
          expect(
            distanceMetres(position, stop),
            closeTo(back, _metresPerSecond + _slack),
          );
        }
      }
    }
    expect(placed, greaterThan(0));
  });

  test('[DATA-3] a service that passes twice is listed once', () async {
    final ArrivalBoard board = await DemoSource(
      FakeNetwork(),
      clock: fixedClock,
    ).arrivals(stopB);
    expect(board.arrivals, hasLength(_perService));
  });

  test('[DATA-2] a refused key stops at once', () async {
    for (final int status in const [_unauthorised, _forbidden]) {
      var calls = 0;
      final client = LtaClient((uri, headers) async {
        calls++;
        return HttpReply(status, '{}');
      }, 'key');
      await expectLater(client.arrivals(stopA), throwsA(isA<KeyRejected>()));
      expect(calls, 1);
    }
  });

  test('[DATA-4] a route row without a service or stop is dropped', () {
    Map<String, Object> row(String service, String stop) => {
      'ServiceNo': service,
      'Direction': 1,
      'BusStopCode': stop,
      'StopSequence': 1,
    };
    expect(parsePatterns([row('', 'a')]), isEmpty);
    expect(parsePatterns([row('5', '')]), isEmpty);
    expect(parsePatterns([row('5', 'a')]), hasLength(1));
  });

  test('[NOTICE-1] the flood alert that holds is the one listed', () {
    final List<ServiceNotice> notices = parseFloodNotices({
      'value': [
        {
          'headline': 'over',
          'expires': monday.subtract(_hour).toIso8601String(),
        },
        {'headline': 'open', 'expires': monday.add(_hour).toIso8601String()},
        {'headline': 'gone', 'msgType': 'Cancel'},
      ],
    }, monday);
    expect([for (final n in notices) n.title], ['open']);
  });

  test('[DATA-3] saved LTA data is used for a day', () async {
    for (final (age, asks) in const [
      (_underADay, false),
      (_aDay, true),
      (_overADay, true),
    ]) {
      var calls = 0;
      final store = MemoryStore();
      await store.write(
        networkCacheName,
        jsonEncode({
          'fetched': monday.subtract(age).toIso8601String(),
          'stops': [
            {
              'BusStopCode': '1',
              'Latitude': baseLatitude,
              'Longitude': baseLongitude,
            },
          ],
          'routes': [
            {
              'ServiceNo': '5',
              'Direction': 1,
              'BusStopCode': '1',
              'StopSequence': 1,
            },
          ],
          'services': <Object>[],
        }),
      );
      final repository = NetworkRepository(
        () async => parseBundle(bundle),
        store,
        clock: fixedClock,
        lta: LtaClient((uri, headers) async {
          calls++;
          return const HttpReply(_unauthorised, '{}');
        }, 'key'),
      );
      expect((await repository.network()).stops, isNotEmpty);
      expect(calls > 0, asks, reason: '$age');
    }
  });

  test('[DATA-3] the road of the best matching route is drawn', () {
    GeoPath line(int north) =>
        GeoPath([pointAt(0, north: north), pointAt(1, north: north)]);
    final List<BusStop> stops = [
      for (final (i, code) in const ['a', 'b', 'c'].indexed) stopAt(code, i),
    ];
    final lta = TransitNetwork(stops, [
      patternOf('5', ['a', 'b', 'c']),
    ]);
    final map = TransitNetwork(stops, [
      patternOf('5', ['c', 'b', 'a'], path: line(1)),
      patternOf('5', ['a', 'b', 'c'], path: line(0)),
    ]);
    expect(
      withPaths(lta, map).patterns.single.path!.points.first,
      pointAt(0),
    );
    final single = TransitNetwork(stops, [
      patternOf('5', ['a'], path: line(1)),
    ]);
    expect(withPaths(lta, single).patterns.single.path, isNotNull);
  });

  test('[DATA-2] two hundred lines of the log are kept', () async {
    final log = DebugLog(MemoryStore(), clock: fixedClock);
    for (var i = 0; i < _keptLines + _extra; i++) {
      await log.add('e$i');
    }
    expect((await log.read()).split('\n'), hasLength(_keptLines));
  });

  test(
    '[EXTRA-3] documents are kept in a folder that is not there yet',
    () async {
      final Directory root = Directory.systemTemp.createTempSync('store');
      final store = FileStore(Directory('${root.path}/a/b'));
      await store.write('favourites.json', '[]');
      expect(await store.read('favourites.json'), '[]');
      root.deleteSync(recursive: true);
    },
  );
}
