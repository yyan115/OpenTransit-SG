import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/data/arrival_cache.dart';
import 'package:opentransit_sg/data/bundled_network.dart';
import 'package:opentransit_sg/data/http_get.dart';
import 'package:opentransit_sg/data/lta_client.dart';
import 'package:opentransit_sg/data/lta_parser.dart';
import 'package:opentransit_sg/data/polyline.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/transit.dart';

import '../../support/fake_http.dart';
import '../../support/fakes.dart';
import '../../support/polyline.dart';
import '../../support/sample.dart';

const int _twice = 2;
const int _third = 3;
const int _ok = 200;
const int _serverError = 500;
const int _clientError = 499;
const int _eightMegabytes = 8388608;
const int _pages = 200;
const int _pageSize = 500;
const int _attempts = 3;
const int _cached = 50;
const Duration _almost = Duration(seconds: 19);
const Duration _stale = Duration(seconds: 20);
const Duration _timeout = Duration(seconds: 10);
const Duration _instant = Duration(milliseconds: 1);
const List<Duration> _backoffs = [
  Duration(milliseconds: 400),
  Duration(milliseconds: 800),
];
const List<int> _broken = [123, 255, 125];
const List<(double, double)> _known = [
  (38.5, -120.2),
  (40.7, -120.95),
  (43.252, -126.453),
];
const double _close = 0.00001;
const double _tooNorth = 91;
const double _tooEast = 181;
const double _edgeNorth = 90;
const double _edgeEast = 180;
const double _latitude = 1.3;
const double _longitude = 103.8;

/// Eight groups, one more than a number may take.
const String _endless = '_______?';

/// Always the largest number that was allowed.
class _Largest implements Random {
  @override
  int nextInt(int max) => max - 1;

  @override
  bool nextBool() => true;

  @override
  double nextDouble() => 0;
}

Future<HttpReply> _fetch(FakeHttp http) => HttpOverrides.runZoned(
  () => httpsGet(Uri.parse('https://example.org'), const {}),
  createHttpClient: http.createHttpClient,
);

String _bundle(Map<String, Object> change) => jsonEncode({
  'date': '2026-12-28',
  'stops': [
    ['10001', 'Named', 'Long Road', _latitude, _longitude],
    ['10002', 'Other', '', _latitude, _longitude],
  ],
  'patterns': [
    {
      's': '5',
      'd': 1,
      'stops': ['10001', '10002'],
      'path': encodeLine(const [
        (_latitude, _longitude),
        (_latitude, _longitude + _close),
      ]),
    },
  ],
  'places': [
    ['Mall', _latitude, _longitude],
  ],
  ...change,
});

void main() {
  test('[DATA-2] an answer of eight megabytes is the most', () async {
    final List<int> full = List.filled(_eightMegabytes, 0);
    final fits = FakeHttp(chunks: [full]);
    expect((await _fetch(fits)).status, _ok);
    expect(fits.followsRedirects, isFalse);
    await expectLater(
      _fetch(
        FakeHttp(
          chunks: [
            full,
            [0],
          ],
        ),
      ),
      throwsA(isA<MalformedData>()),
    );
  });

  test('[DATA-2] damaged letters do not stop an answer', () async {
    final HttpReply reply = await _fetch(FakeHttp(chunks: [_broken]));
    expect(reply.body.length, _broken.length);
  });

  test('[DATA-2] an answer that never comes ends after ten seconds', () {
    fakeAsync((async) {
      TransitFailure? failure;
      Future<void> ask() async {
        try {
          await _fetch(FakeHttp(silent: true));
        } on TransitFailure catch (e) {
          failure = e;
        }
      }

      unawaited(ask());
      async.elapse(_timeout - _instant);
      expect(failure, isNull);
      async.elapse(_instant);
      expect(failure, isA<TimedOut>());
    });
  });

  test('[DATA-2] a server error is tried three times with a wait', () async {
    final waits = <Duration>[];
    var calls = 0;
    int status = _serverError;
    final client = LtaClient(
      (uri, headers) async {
        calls++;
        return HttpReply(status, '{}');
      },
      'key',
      sleep: (duration) async => waits.add(duration),
      random: _Largest(),
    );
    await expectLater(client.arrivals(stopA), throwsA(isA<ServerFailure>()));
    expect(calls, _attempts);
    expect(waits, _backoffs);
    calls = 0;
    status = _clientError;
    await expectLater(client.arrivals(stopA), throwsA(isA<ServerFailure>()));
    expect(calls, 1);
  });

  test('[DATA-2] pages that never end are given up', () async {
    var calls = 0;
    final String page = jsonEncode({
      'value': List.filled(_pageSize, <String, Object>{}),
    });
    final client = LtaClient((uri, headers) async {
      calls++;
      return HttpReply(_ok, page);
    }, 'key');
    await expectLater(client.all('BusStops'), throwsA(isA<MalformedData>()));
    expect(calls, _pages);
  });

  test('[DATA-2] a board is asked again after twenty seconds', () async {
    DateTime now = monday;
    final source = FakeArrivals(
      (stop) => boardOf(stop, const [], at: now),
    );
    final cache = ArrivalCache(source, clock: () => now);
    await cache.arrivals(stopA);
    now = monday.add(_almost);
    await cache.arrivals(stopA);
    expect(source.asked, hasLength(1));
    now = monday.add(_stale);
    await cache.arrivals(stopA);
    expect(source.asked, hasLength(_twice));
  });

  test('[DATA-2] fifty boards are kept and no more', () async {
    final source = FakeArrivals((stop) => boardOf(stop, const []));
    final cache = ArrivalCache(source, clock: fixedClock);
    for (var i = 0; i < _cached; i++) {
      await cache.arrivals('$i');
    }
    await cache.arrivals('0');
    expect(source.asked, hasLength(_cached));
    await cache.arrivals('new');
    await cache.arrivals('0');
    expect(source.asked, hasLength(_cached + _twice));
  });

  test('[MAP-1] reads the line of the example of the format', () {
    final List<GeoPoint> line = decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');
    expect(line, hasLength(_known.length));
    for (var i = 0; i < _known.length; i++) {
      expect(line[i].latitude, closeTo(_known[i].$1, _close));
      expect(line[i].longitude, closeTo(_known[i].$2, _close));
    }
  });

  test('[DATA-4] a line off the earth or too long is refused', () {
    expect(decodePolyline(encodeLine(const [(_tooNorth, 0)])), isEmpty);
    expect(decodePolyline(encodeLine(const [(0, _tooEast)])), isEmpty);
    expect(
      decodePolyline(encodeLine(const [(_edgeNorth, _edgeEast)])),
      hasLength(1),
    );
    expect(decodePolyline('$_endless?'), isEmpty);
  });

  test('[DATA-4] only real positions are read', () {
    expect(positionOf('NaN', _longitude), isNull);
    expect(positionOf(_latitude, 'Infinity'), isNull);
    expect(positionOf(0, 0), isNull);
    expect(positionOf(0, _longitude), isNotNull);
    expect(positionOf(_latitude, 0), isNotNull);
    expect(positionOf(_tooNorth, _longitude), isNull);
    expect(positionOf(_latitude, _tooEast), isNull);
    expect(positionOf(_edgeNorth, _edgeEast), isNotNull);
  });

  test('[DATA-4] the built in network keeps names, roads and places', () {
    final BundledData data = parseBundle(_bundle(const {}));
    final BusStop stop = data.network.stops['10001']!;
    expect(stop.name, 'Named');
    expect(stop.road, 'Long Road');
    expect(data.places.single.location.longitude, _longitude);
    expect(data.network.patterns.single.path, isNotNull);
    final String onePoint = _bundle({
      'patterns': [
        {
          's': '5',
          'd': 1,
          'stops': ['10001'],
          'path': encodeLine(const [(_latitude, _longitude)]),
        },
      ],
    });
    expect(parseBundle(onePoint).network.patterns.single.path, isNull);
    expect(
      () => parseBundle(_bundle(const {'patterns': <Object>[]})),
      throwsA(isA<MalformedData>()),
    );
    expect(
      () => parseBundle(_bundle(const {'stops': <Object>[]})),
      throwsA(isA<MalformedData>()),
    );
  });

  test('[STOP-3] stops of a route are put in order', () {
    Map<String, Object> row(String stop, int order) => {
      'ServiceNo': '5',
      'Direction': 1,
      'BusStopCode': stop,
      'StopSequence': order,
    };
    final ServicePattern pattern = parsePatterns([
      row('c', _third),
      row('a', 1),
      {'ServiceNo': '5', 'Direction': 1, 'BusStopCode': 'x'},
      row('b', _twice),
    ]).single;
    expect([for (final s in pattern.stops) s.stopCode], ['a', 'b', 'c']);
  });

  test('[DATA-4] a stop without a name takes its code', () {
    final List<BusStop> stops = parseStops([
      {'BusStopCode': '1', 'Latitude': _latitude, 'Longitude': _longitude},
      {
        'BusStopCode': '2',
        'Description': 'Gate',
        'Latitude': _latitude,
        'Longitude': _longitude,
      },
    ]);
    expect([for (final s in stops) s.name], ['1', 'Gate']);
  });

  test('[NOTICE-1] only alerts that still hold are listed', () {
    Map<String, Object> alert(String id, {DateTime? until, String? type}) => {
      'identifier': id,
      'msgType': type ?? 'Alert',
      'headline': id,
      if (until != null) 'expires': until.toIso8601String(),
    };
    final Map<String, Object> answer = {
      'value': [
        alert('over', until: monday.subtract(_stale)),
        alert('open', until: monday.add(_stale)),
        alert('gone', type: 'Cancel'),
      ],
    };
    expect(parseFloodNotices(answer, monday), hasLength(1));
  });
}
