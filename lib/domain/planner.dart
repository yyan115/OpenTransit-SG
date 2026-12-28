import 'geo.dart';
import 'journey.dart';
import 'transit.dart';

/// Longest walk to a stop.
const double walkRadiusMetres = 600;

/// Stops considered at each end.
const int stopsPerEnd = 8;

/// Most trips offered.
const int journeyLimit = 6;

/// Cost of a stop in walking metres.
const double metresPerStop = 250;

/// Cost of a change in walking metres.
const double metresPerTransfer = 1500;

/// Finds direct trips and trips with one change.
class JourneyPlanner {
  /// Creates a [JourneyPlanner].
  const new(this.network);

  /// Stops and routes.
  final TransitNetwork network;

  /// The best trips from one point to another.
  List<Journey> plan(GeoPoint origin, GeoPoint destination) {
    final Map<String, double> starts = _near(origin);
    final Map<String, double> ends = _near(destination);
    final found = <String, Journey>{};
    for (final Journey journey in [
      ..._direct(starts, ends),
      ..._oneChange(starts, ends),
    ]) {
      final Journey? best = found[journey.key];
      if (best == null || cost(journey) < cost(best)) {
        found[journey.key] = journey;
      }
    }
    final List<Journey> ranked = found.values.toList()
      ..sort((a, b) => cost(a).compareTo(cost(b)));
    assert(ranked.every((j) => j.transfers <= 1), 'one change at most');
    final List<Journey> result = ranked.take(journeyLimit).toList();
    assert(result.length <= journeyLimit, 'the limit holds');
    return result;
  }

  /// Lower is better.
  static double cost(Journey journey) {
    assert(journey.walkMetres >= 0, 'walking is not negative');
    assert(journey.stopCount > 0, 'a ride has stops');
    return journey.walkMetres +
        journey.stopCount * metresPerStop +
        journey.transfers * metresPerTransfer;
  }

  /// Walking distance to each stop close to [point].
  Map<String, double> _near(GeoPoint point) {
    final List<BusStop> stops = network.stopsNear(
      point,
      radius: walkRadiusMetres,
      limit: stopsPerEnd,
    );
    assert(stops.length <= stopsPerEnd, 'the limit holds');
    final Map<String, double> result = {
      for (final stop in stops) stop.code: distanceMetres(point, stop.location),
    };
    assert(result.values.every((d) => d <= walkRadiusMetres), 'near');
    return result;
  }

  Iterable<Journey> _direct(
    Map<String, double> starts,
    Map<String, double> ends,
  ) sync* {
    assert(starts.values.every((d) => d >= 0), 'walking distances');
    assert(ends.values.every((d) => d >= 0), 'walking distances');
    for (final MapEntry<String, double> start in starts.entries) {
      for (final ServicePattern pattern in network.patternsAt(start.key)) {
        final int board = pattern.indexOf(start.key);
        for (int i = board + 1; i < pattern.stops.length; i++) {
          final double? end = ends[pattern.stops[i].stopCode];
          if (end != null) {
            yield Journey([Leg(pattern, board, i)], start.value + end);
          }
        }
      }
    }
  }

  /// For each stop, the second legs that lead to a destination stop.
  Map<String, List<(Leg, double)>> _lastLegs(Map<String, double> ends) {
    final result = <String, List<(Leg, double)>>{};
    for (final MapEntry<String, double> end in ends.entries) {
      for (final ServicePattern pattern in network.patternsAt(end.key)) {
        final int alight = pattern.indexOf(end.key);
        for (var i = 0; i < alight; i++) {
          result.putIfAbsent(pattern.stops[i].stopCode, () => []).add((
            Leg(pattern, i, alight),
            end.value,
          ));
        }
      }
    }
    assert(result.values.every((l) => l.isNotEmpty), 'no empty entry');
    assert(ends.isNotEmpty || result.isEmpty, 'legs need destinations');
    return result;
  }

  Iterable<Journey> _oneChange(
    Map<String, double> starts,
    Map<String, double> ends,
  ) sync* {
    assert(starts.values.every((d) => d >= 0), 'walking distances');
    assert(ends.values.every((d) => d >= 0), 'walking distances');
    final Map<String, List<(Leg, double)>> lastLegs = _lastLegs(ends);
    for (final MapEntry<String, double> start in starts.entries) {
      for (final ServicePattern first in network.patternsAt(start.key)) {
        yield* _changes(first, start, lastLegs);
      }
    }
  }

  Iterable<Journey> _changes(
    ServicePattern first,
    MapEntry<String, double> start,
    Map<String, List<(Leg, double)>> lastLegs,
  ) sync* {
    assert(start.value >= 0, 'a walking distance');
    assert(first.indexOf(start.key) != notFound, 'the service stops there');
    final int board = first.indexOf(start.key);
    for (int i = board + 1; i < first.stops.length; i++) {
      final List<(Leg, double)> options =
          lastLegs[first.stops[i].stopCode] ?? const <(Leg, double)>[];
      for (final (second, endWalk) in options) {
        if (second.service != first.service) {
          yield Journey(
            [Leg(first, board, i), second],
            start.value + endWalk,
          );
        }
      }
    }
  }
}
