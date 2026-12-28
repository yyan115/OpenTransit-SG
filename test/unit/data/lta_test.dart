import 'dart:convert';
import 'dart:math';

import 'package:opentransit_sg/data/http_get.dart';
import 'package:opentransit_sg/data/lta_client.dart';
import 'package:opentransit_sg/data/lta_parser.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/notice.dart';
import 'package:opentransit_sg/domain/transit.dart';
import 'package:test/test.dart';

import '../../support/lta_samples.dart';
import '../../support/sample.dart';

const int _ok = 200;
const int _unauthorised = 401;
const int _notFound = 404;
const int _busy = 503;
const int _seed = 7;
const String _key = 'key';
const int _fullPage = 500;
const int _partPage = 3;
const int _threeArrivals = 3;
const int _twoStops = 2;

Json _json(String text) => jsonDecode(text) as Json;

/// Answers with the given replies in turn.
class _Fake {
  new(this.replies);

  final List<Object> replies;
  final List<Uri> asked = [];
  final List<Duration> waits = [];

  Future<HttpReply> get(Uri uri, Map<String, String> headers) async {
    asked.add(uri);
    expect(headers['AccountKey'], _key);
    final Object next = replies.length > 1
        ? replies.removeAt(0)
        : replies.first;
    if (next is TransitFailure) {
      throw next;
    }
    return next as HttpReply;
  }

  Future<void> sleep(Duration duration) async => waits.add(duration);

  LtaClient client() => LtaClient(
    get,
    _key,
    clock: fixedClock,
    sleep: sleep,
    random: Random(_seed),
  );
}

void main() {
  test('[STOP-1] reads arrivals and leaves out broken ones', () {
    final ArrivalBoard board = parseBoard(
      _json(busArrivalSample),
      stopA,
      monday,
    );
    expect(board.arrivals, hasLength(_threeArrivals));
    final Arrival first = board.arrivals.first;
    expect(first.vehicle.deck, DeckType.double);
    expect(first.vehicle.wheelchair, isTrue);
    expect(first.timing.monitored, isTrue);
    expect(first.position, isNotNull);
    final Arrival last = board.arrivals.last;
    expect(last.position, isNull);
    expect(last.timing.monitored, isFalse);
    expect(last.vehicle.crowd, CrowdLevel.limitedStanding);
    expect(board.arrivals[1].vehicle.crowd, CrowdLevel.unknown);
    expect(board.arrivals[1].position, isNull);
  });

  test('[DATA-3] reads stops, routes and intervals', () {
    final List<BusStop> stops = parseStops(
      objectsOf(_json(stopsPage)['value']),
    );
    expect(stops, hasLength(_twoStops));
    expect(stops.last.name, stopB);
    final ServicePattern pattern = parsePatterns(
      objectsOf(_json(routesPage)['value']),
    ).single;
    expect(pattern.stops.first.stopCode, stopA);
    expect(pattern.stops.last.hours!.sunday, isNull);
    final Map<String, Frequency> often = parseFrequencies(
      objectsOf(_json(servicesPage)['value']),
    );
    expect(often.keys, ['1']);
    expect(objectsOf('no'), isEmpty);
    expect(numberOf(true), isNull);
    expect(wholeOf('4'), int.parse('4'));
  });

  test('[NOTICE-1] reads disruptions and floods', () {
    final ServiceNotice train = parseTrainNotices(_json(trainDisrupted)).single;
    expect(train.title, 'NEL');
    expect(train.message, 'Free bus rides');
    expect(parseTrainNotices(_json(trainNormal)), isEmpty);
    expect(parseTrainNotices(_json('{"value":1}')), isEmpty);
    expect(
      parseTrainNotices(_json('{"value":{"Status":2}}')).single.title,
      'MRT',
    );
    final ServiceNotice flood = parseFloodNotices(
      _json(floods),
      monday,
    ).single;
    expect(flood.kind, NoticeKind.flood);
  });

  test('[PRIV-1] asks only the LTA server for a stop', () async {
    final fake = _Fake([const HttpReply(_ok, busArrivalSample)]);
    final ArrivalBoard board = await fake.client().arrivals(stopA);
    expect(board.fetchedAt, monday);
    expect(fake.asked.single.host, ltaHost);
    expect(fake.asked.single.scheme, 'https');
    expect(fake.asked.single.queryParameters['BusStopCode'], stopA);
  });

  test('[DATA-2] tries again after passing failures', () async {
    final fake = _Fake([
      const NoConnection(),
      const TimedOut(),
      const HttpReply(_ok, busArrivalSample),
    ]);
    await fake.client().arrivals(stopA);
    expect(fake.asked, hasLength(maxAttempts));
    expect(fake.waits, hasLength(maxAttempts - 1));
    final busy = _Fake([const HttpReply(_busy, '')]);
    await expectLater(
      busy.client().arrivals(stopA),
      throwsA(isA<ServerFailure>()),
    );
    expect(busy.asked, hasLength(maxAttempts));
  });

  test('[DATA-2] refusals are not tried again', () async {
    for (final (status, matcher) in [
      (_unauthorised, isA<KeyRejected>()),
      (_notFound, isA<ServerFailure>()),
    ]) {
      final fake = _Fake([HttpReply(status, '')]);
      await expectLater(fake.client().arrivals(stopA), throwsA(matcher));
      expect(fake.asked, hasLength(1));
    }
  });

  test('[DATA-2] a missing key or unreadable answer is named', () async {
    final keyless = LtaClient(
      _Fake([const HttpReply(_ok, '{}')]).get,
      '',
    );
    await expectLater(keyless.arrivals(stopA), throwsA(isA<KeyMissing>()));
    final fake = _Fake([const HttpReply(_ok, '[1]')]);
    await expectLater(
      fake.client().arrivals(stopA),
      throwsA(isA<MalformedData>()),
    );
  });

  test('[DATA-3] reads every page of a list', () async {
    final String full = jsonEncode({
      'value': [for (var i = 0; i < _fullPage; i++) <String, Object>{}],
    });
    final String part = jsonEncode({
      'value': [for (var i = 0; i < _partPage; i++) <String, Object>{}],
    });
    final fake = _Fake([HttpReply(_ok, full), HttpReply(_ok, part)]);
    expect(
      await fake.client().all('BusStops'),
      hasLength(_fullPage + _partPage),
    );
    expect(fake.asked.last.queryParameters[r'$skip'], '$_fullPage');
    final endless = _Fake([HttpReply(_ok, full)]);
    await expectLater(
      endless.client().all('BusStops'),
      throwsA(isA<MalformedData>()),
    );
  });

  test('[NOTICE-1] asks for both kinds of notice', () async {
    final fake = _Fake([
      const HttpReply(_ok, trainDisrupted),
      const HttpReply(_ok, floods),
    ]);
    expect(await fake.client().notices(), hasLength(_twoStops));
  });
}
