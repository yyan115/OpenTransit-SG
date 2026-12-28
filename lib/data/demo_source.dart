import '../domain/arrival.dart';
import '../domain/geo.dart';
import '../domain/geo_path.dart';
import '../domain/notice.dart';
import '../domain/ports.dart';
import '../domain/transit.dart';

/// Made up arrivals for demo builds. The screens mark them.
class DemoSource implements ArrivalSource, NoticeSource {
  /// Creates a [DemoSource].
  const new(this._network, {this.clock = DateTime.now});

  final NetworkSource _network;

  /// The current time.
  final Clock clock;

  static const int _shortestHeadway = 5;
  static const int _headwaySpread = 9;
  static const int _busesShown = 3;
  static const double _busSpeed = 5;
  static const int _hashFactor = 31;
  static const int _hashRange = 1000003;

  @override
  Future<List<ServiceNotice>> notices() async => const [];

  @override
  Future<ArrivalBoard> arrivals(String stopCode) async {
    assert(stopCode.isNotEmpty, 'a stop code');
    final TransitNetwork network = await _network.network();
    final DateTime now = clock();
    final arrivals = <Arrival>[];
    final seen = <String>{};
    for (final ServicePattern pattern in network.patternsAt(stopCode)) {
      if (!seen.add(pattern.service)) {
        continue;
      }
      arrivals.addAll(_service(network, pattern, stopCode, now));
    }
    assert(seen.length <= arrivals.length, 'each service has a bus');
    return ArrivalBoard(stopCode, arrivals, fetchedAt: now);
  }

  Iterable<Arrival> _service(
    TransitNetwork network,
    ServicePattern pattern,
    String stopCode,
    DateTime now,
  ) sync* {
    final int seed = _seed('${pattern.service} $stopCode');
    final headway = Duration(
      minutes: _shortestHeadway + seed % _headwaySpread,
    );
    final int since =
        now.millisecondsSinceEpoch + seed * Duration.millisecondsPerSecond;
    final int untilNext =
        headway.inMilliseconds - since % headway.inMilliseconds;
    assert(untilNext > 0, 'the next bus is ahead');
    assert(headway.inMinutes >= _shortestHeadway, 'a headway');
    for (var bus = 0; bus < _busesShown; bus++) {
      final Duration wait = Duration(milliseconds: untilNext) + headway * bus;
      yield Arrival(
        Trip(pattern.service, destinationCode: pattern.destinationCode),
        ArrivalTiming(now.add(wait), monitored: bus < _busesShown - 1),
        vehicle: VehicleInfo(
          crowd:
              CrowdLevel.values[(seed + bus) % (CrowdLevel.values.length - 1)],
          deck: DeckType.values[(seed + bus) % (DeckType.values.length - 1)],
          wheelchair: (seed + bus).isEven,
        ),
        position: _position(network, pattern, stopCode, wait),
      );
    }
  }

  /// Where a bus is that reaches the stop after [wait].
  GeoPoint? _position(
    TransitNetwork network,
    ServicePattern pattern,
    String stopCode,
    Duration wait,
  ) {
    final BusStop? stop = network.stops[stopCode];
    final GeoPath? path = pattern.path;
    if (stop == null || path == null) {
      return null;
    }
    final double behind = wait.inSeconds * _busSpeed;
    assert(behind >= 0, 'the bus is behind the stop');
    final double at = path.distanceAlong(stop.location) - behind;
    assert(at <= path.length, 'on the road');
    return at < 0 ? null : path.positionAt(at).point;
  }

  static int _seed(String text) {
    var hash = 0;
    for (final int unit in text.codeUnits) {
      hash = (hash * _hashFactor + unit) % _hashRange;
    }
    assert(hash >= 0, 'not negative');
    assert(hash < _hashRange, 'in range');
    return hash;
  }
}
