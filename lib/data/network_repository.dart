import 'dart:convert';

import '../domain/failure.dart';
import '../domain/json.dart';
import '../domain/ports.dart';
import '../domain/search.dart';
import '../domain/transit.dart';
import 'bundled_network.dart';
import 'lta_client.dart';
import 'lta_parser.dart';

/// File of the saved LTA network.
const String networkCacheName = 'lta-network.json';

/// How long the saved network is used.
const Duration networkLifetime = Duration(days: 1);

/// LTA's stops and timetables drawn along the lines of the bundled map data.
/// Without LTA data the bundled network is used and [origin] says so.
class NetworkRepository implements NetworkSource {
  /// Creates a [NetworkRepository].
  new(
    this._bundle,
    this._store, {
    this.lta,
    this.clock = DateTime.now,
  });

  final Future<BundledData> Function() _bundle;
  final DocumentStore _store;

  /// The LTA client, or null in a demo build.
  final LtaClient? lta;

  /// The current time.
  final Clock clock;
  @override
  NetworkOrigin origin = NetworkOrigin.bundled;
  BundledData? _loaded;
  Future<TransitNetwork>? _network;

  Future<BundledData> _bundled() async => _loaded ??= await _bundle();

  @override
  Future<List<Place>> places() async => (await _bundled()).places;

  @override
  Future<String> mapDataDate() async => (await _bundled()).date;

  @override
  Future<TransitNetwork> network() => _network ??= _build();

  Future<TransitNetwork> _build() async {
    final BundledData bundled = await _bundled();
    final (DateTime, TransitNetwork)? saved = _parse(
      await _store.read(networkCacheName),
    );
    final bool fresh =
        saved != null && clock().difference(saved.$1) < networkLifetime;
    if (fresh) {
      return _use(NetworkOrigin.savedLta, saved.$2, bundled);
    }
    final LtaClient? client = lta;
    if (client != null) {
      try {
        return await _download(client, bundled);
      } on TransitFailure {
        _network = null;
      }
    }
    if (saved != null) {
      return _use(NetworkOrigin.savedLta, saved.$2, bundled);
    }
    origin = NetworkOrigin.bundled;
    assert(bundled.network.patterns.isNotEmpty, 'a usable network');
    assert(origin != NetworkOrigin.lta, 'no LTA data');
    return bundled.network;
  }

  Future<TransitNetwork> _download(
    LtaClient client,
    BundledData bundled,
  ) async {
    final document = <String, Object>{
      'fetched': clock().toIso8601String(),
      'stops': await client.all('BusStops'),
      'services': await client.all('BusServices'),
      'routes': await client.all('BusRoutes'),
    };
    final (DateTime, TransitNetwork)? parsed = _parse(jsonEncode(document));
    if (parsed == null) {
      throw const MalformedData();
    }
    await _store.write(networkCacheName, jsonEncode(document));
    assert(parsed.$2.patterns.isNotEmpty, 'routes arrived');
    assert(parsed.$2.stops.isNotEmpty, 'stops arrived');
    return _use(NetworkOrigin.lta, parsed.$2, bundled);
  }

  TransitNetwork _use(
    NetworkOrigin from,
    TransitNetwork network,
    BundledData bundled,
  ) {
    assert(network.patterns.isNotEmpty, 'routes');
    assert(bundled.network.patterns.isNotEmpty, 'road lines');
    origin = from;
    return withPaths(network, bundled.network);
  }

  static (DateTime, TransitNetwork)? _parse(String? text) {
    assert(text == null || text.isNotEmpty || text.isEmpty, 'any saved text');

    if (text == null) {
      return null;
    }
    final Object? json = tryDecodeJson(text);
    if (json is! Json) {
      return null;
    }
    final DateTime? fetched = DateTime.tryParse(textOf(json['fetched']));
    final List<BusStop> stops = parseStops(objectsOf(json['stops']));
    final List<ServicePattern> patterns = parsePatterns(
      objectsOf(json['routes']),
    );
    if (fetched == null || stops.isEmpty || patterns.isEmpty) {
      return null;
    }
    final network = TransitNetwork(
      stops,
      patterns,
      frequencies: parseFrequencies(objectsOf(json['services'])),
    );
    return (fetched, network);
  }
}

/// Gives each LTA pattern the road line of the bundled pattern that shares the
/// most stops with it.
TransitNetwork withPaths(TransitNetwork lta, TransitNetwork map) {
  final List<ServicePattern> patterns = [
    for (final pattern in lta.patterns)
      ServicePattern(
        pattern.service,
        pattern.direction,
        pattern.stops,
        path: _bestMatch(pattern, map)?.path,
      ),
  ];
  assert(patterns.length == lta.patterns.length, 'every pattern is kept');
  assert(patterns.every((p) => p.stops.isNotEmpty), 'with its stops');
  return TransitNetwork(
    lta.stops.values,
    patterns,
    frequencies: lta.frequencies,
  );
}

ServicePattern? _bestMatch(ServicePattern pattern, TransitNetwork map) {
  final Set<String> codes = {for (final stop in pattern.stops) stop.stopCode};
  ServicePattern? best;
  var bestScore = 0;
  for (final ServicePattern candidate in map.patternsOf(pattern.service)) {
    var score = 0;
    var last = 0;
    for (final RouteStop stop in candidate.stops) {
      final int at = pattern.indexOf(stop.stopCode, from: last);
      if (codes.contains(stop.stopCode) && at != notFound) {
        score++;
        last = at;
      }
    }
    if (score > bestScore) {
      best = candidate;
      bestScore = score;
    }
  }
  assert(bestScore >= 0, 'a count of stops');
  assert(best == null || bestScore > 0, 'a match shares stops');
  return best;
}
