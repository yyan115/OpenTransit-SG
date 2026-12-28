import 'package:opentransit_sg/data/arrival_cache.dart';
import 'package:opentransit_sg/data/bundled_network.dart';
import 'package:opentransit_sg/data/debug_log.dart';
import 'package:opentransit_sg/data/demo_source.dart';
import 'package:opentransit_sg/data/http_get.dart';
import 'package:opentransit_sg/data/lta_client.dart';
import 'package:opentransit_sg/data/network_repository.dart';
import 'package:opentransit_sg/data/polyline.dart';
import 'package:opentransit_sg/data/user_data.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:opentransit_sg/domain/transit.dart';
import 'package:test/test.dart';

import '../../../tool/src/polyline_encoder.dart';
import '../../support/fakes.dart';
import '../../support/lta_samples.dart';
import '../../support/sample.dart';

const int _ok = 200;
const int _down = 500;
const Duration _short = Duration(seconds: 5);
const Duration _long = Duration(seconds: 25);
const Duration _twoDays = Duration(days: 2);
const int _two = 2;
const int _manyStops = 60;
const int _extraLines = 5;

final BundledData _bundled = parseBundle(bundle);

Future<HttpReply> _lta(Uri uri, Map<String, String> headers) async {
  final String path = uri.path.split('/').last;
  return HttpReply(_ok, switch (path) {
    'BusStops' => stopsPage,
    'BusServices' => servicesPage,
    _ => routesPage,
  });
}

Future<void> _noWait(Duration duration) async {}

NetworkRepository _repository(
  MemoryStore store, {
  LtaClient? lta,
  DateTime Function() clock = fixedClock,
}) => NetworkRepository(() async => _bundled, store, lta: lta, clock: clock);

void main() {
  test('[DATA-3] reads the bundled network', () {
    expect(_bundled.network.stops.keys, [stopA, stopB]);
    expect(_bundled.network.patterns.map((p) => p.service), ['1', '5']);
    expect(_bundled.network.patterns.first.path, isNotNull);
    expect(_bundled.network.patterns.last.path, isNull);
    expect(_bundled.places.single.name, 'Sample Mall');
    expect(() => parseBundle('[]'), throwsA(isA<MalformedData>()));
    expect(() => parseBundle('{}'), throwsA(isA<MalformedData>()));
  });

  test('[DATA-3] without a key the bundled network is used', () async {
    final NetworkRepository repository = _repository(MemoryStore());
    final TransitNetwork network = await repository.network();
    expect(repository.origin, NetworkOrigin.bundled);
    expect(network.stops, contains(stopA));
    expect(await repository.places(), hasLength(1));
    expect(await repository.mapDataDate(), '2026-12-28');
  });

  test('[DATA-3] LTA data is downloaded, saved and reused', () async {
    final store = MemoryStore();
    final NetworkRepository first = _repository(
      store,
      lta: LtaClient(_lta, 'k'),
    );
    final TransitNetwork network = await first.network();
    expect(first.origin, NetworkOrigin.lta);
    expect(network.patterns.single.path, isNotNull);
    expect(network.frequencies, contains('1'));
    final NetworkRepository second = _repository(store);
    await second.network();
    expect(second.origin, NetworkOrigin.savedLta);
    expect(await first.network(), same(network));
  });

  test('[DATA-3] old saved data is used when LTA is down', () async {
    final store = MemoryStore();
    await _repository(store, lta: LtaClient(_lta, 'k')).network();
    final NetworkRepository later = _repository(
      store,
      lta: LtaClient(
        (uri, headers) async => const HttpReply(_down, ''),
        'k',
        sleep: _noWait,
      ),
      clock: () => monday.add(_twoDays),
    );
    await later.network();
    expect(later.origin, NetworkOrigin.savedLta);
  });

  test('[DATA-3] unreadable answers and files fall back', () async {
    final store = MemoryStore()
      ..files[networkCacheName] = '{"fetched":"2026-12-28T00:00:00"}';
    final NetworkRepository repository = _repository(
      store,
      lta: LtaClient((uri, headers) async => const HttpReply(_ok, '{}'), 'k'),
    );
    await repository.network();
    expect(repository.origin, NetworkOrigin.bundled);
    store.files[networkCacheName] = 'broken';
    await _repository(store).network();
  });

  test('[MAP-1] LTA patterns take the bundled road of most stops', () {
    final TransitNetwork map = sampleNetwork();
    final lta = TransitNetwork(map.stops.values, [
      patternOf('1', [stopD, stopC, stopB]),
      patternOf('2', [stopA]),
    ]);
    final TransitNetwork joined = withPaths(lta, map);
    expect(joined.patterns.first.path, map.patterns[1].path);
    expect(joined.patterns.last.path, isNull);
  });

  test('[DATA-1] asks a stop at most every 20 seconds', () async {
    DateTime now = monday;
    final source = FakeArrivals();
    final cache = ArrivalCache(source, clock: () => now);
    final ArrivalBoard first = await cache.arrivals(stopA);
    now = now.add(_short);
    expect(await cache.arrivals(stopA), same(first));
    now = now.add(_long);
    source.answer = (stop) => boardOf(stop, [], at: now);
    await cache.arrivals(stopA);
    expect(source.asked, hasLength(_two));
    final Future<ArrivalBoard> one = cache.arrivals(stopB);
    final Future<ArrivalBoard> two = cache.arrivals(stopB);
    expect(await one, same(await two));
    for (var i = 0; i < _manyStops; i++) {
      await cache.arrivals('$i');
    }
    source.failure = const NoConnection();
    await expectLater(cache.arrivals(stopC), throwsA(isA<NoConnection>()));
  });

  test('[DATA-2] failures are logged without places', () async {
    final store = MemoryStore();
    final log = DebugLog(store, clock: fixedClock);
    await log.add('timed-out');
    expect(await log.read(), contains('timed-out'));
    // A time and the name of the failure, and nothing about the rider.
    expect((await log.read()).split(' '), hasLength(_two));
    for (var i = 0; i < maxLogLines + _extraLines; i++) {
      await log.add('e$i');
    }
    expect((await log.read()).split('\n'), hasLength(maxLogLines));
    expect(await DebugLog(MemoryStore()).read(), isEmpty);
  });

  test('[EXTRA-3] favourites and settings are kept', () async {
    final data = UserData(MemoryStore());
    expect((await data.favourites()).entries, isEmpty);
    expect((await data.settings()).theme, ThemeChoice.system);
    await data.saveFavourites(Favourites([const Favourite(stopA)]));
    await data.saveSettings(const AppSettings(theme: ThemeChoice.dark));
    expect((await data.favourites()).groupOf(stopA), isNotNull);
    expect((await data.settings()).theme, ThemeChoice.dark);
  });

  test('[MAP-1] polylines round trip and refuse broken text', () {
    final List<GeoPoint> points = [pointAt(0), pointAt(1, north: 1)];
    final List<GeoPoint> read = decodePolyline(encodePolyline(points));
    for (var i = 0; i < points.length; i++) {
      expect(distanceMetres(read[i], points[i]), lessThan(1));
    }
    expect(encodePolyline([]), isEmpty);
    for (final bad in ['?', ' ?', '~~~~~~~~~~', '_ouce@?']) {
      expect(decodePolyline(bad), isEmpty, reason: bad);
    }
  });

  test('[STOP-1] demo arrivals are marked and follow the road', () async {
    final demo = DemoSource(FakeNetwork(), clock: fixedClock);
    final ArrivalBoard board = await demo.arrivals(stopC);
    expect({for (final a in board.arrivals) a.trip.service}, {'1', '2'});
    expect(board.arrivals.any((a) => !a.timing.monitored), isTrue);
    var placed = false;
    for (var minute = 0; minute < _manyStops; minute++) {
      final at = DemoSource(
        FakeNetwork(),
        clock: () => monday.add(Duration(minutes: minute)),
      );
      final ArrivalBoard end = await at.arrivals(stopD);
      placed = placed || end.arrivals.any((a) => a.position != null);
    }
    expect(placed, isTrue);
    expect(await demo.notices(), isEmpty);
    final bare = DemoSource(
      FakeNetwork(
        value: TransitNetwork(const [], [
          patternOf('1', [stopA]),
        ]),
      ),
    );
    expect((await bare.arrivals(stopA)).arrivals.first.position, isNull);
  });
}
