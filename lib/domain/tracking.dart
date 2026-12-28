import 'arrival.dart';
import 'geo.dart';
import 'geo_path.dart';

/// The largest move of one bus between two updates.
const double maxJumpMetres = 700;

/// Smaller moves keep the direction.
const double minMoveMetres = 8;

/// A bus followed between updates.
class TrackedBus {
  /// Creates a [TrackedBus].
  const new(this.id, this.arrival, this.position, {this.bearing = 0})
    : assert(id >= 0, 'id is not negative'),
      assert(bearing >= 0, 'bearing is not negative');

  /// Given by the app because LTA sends no vehicle number.
  final int id;

  /// The bus.
  final Arrival arrival;

  /// Position of the bus, or null.
  final GeoPoint position;

  /// Direction of travel in degrees from north.
  final double bearing;

  /// Service number of the bus.
  String get service => arrival.trip.service;
}

/// Matches the buses of one update to the buses of the one before.
class VehicleTracker {
  final List<TrackedBus> _buses = [];
  var _nextId = 0;

  /// The buses now tracked.
  List<TrackedBus> get buses => List.unmodifiable(_buses);

  /// Matches a new board to the tracked buses.
  List<TrackedBus> update(ArrivalBoard board) {
    final List<TrackedBus> unmatched = [..._buses];
    final next = <TrackedBus>[];
    for (final Arrival arrival in board.arrivals) {
      final GeoPoint? position = arrival.position;
      if (position == null) {
        continue;
      }
      final TrackedBus? match = _closest(unmatched, arrival, position);
      if (match != null) {
        final bool removed = unmatched.remove(match);
        assert(removed, 'the match was in the list');
      }
      next.add(_track(match, arrival, position));
    }
    _buses
      ..clear()
      ..addAll(next);
    assert(next.map((b) => b.id).toSet().length == next.length, 'unique ids');
    return buses;
  }

  TrackedBus _track(TrackedBus? match, Arrival arrival, GeoPoint position) {
    assert(position.latitude.isFinite, 'a position');
    assert(match == null || match.id >= 0, 'a known bus');
    if (match == null) {
      return TrackedBus(_nextId++, arrival, position);
    }
    final bool moved =
        distanceMetres(match.position, position) >= minMoveMetres;
    return TrackedBus(
      match.id,
      arrival,
      position,
      bearing: moved ? bearingDegrees(match.position, position) : match.bearing,
    );
  }

  TrackedBus? _closest(
    List<TrackedBus> candidates,
    Arrival arrival,
    GeoPoint position,
  ) {
    TrackedBus? best;
    double bestGap = maxJumpMetres;
    for (final bus in candidates) {
      final bool same =
          bus.service == arrival.trip.service &&
          bus.arrival.trip.destinationCode == arrival.trip.destinationCode;
      if (!same) {
        continue;
      }
      final double gap = distanceMetres(bus.position, position);
      if (gap <= bestGap) {
        best = bus;
        bestGap = gap;
      }
    }
    assert(bestGap >= 0, 'a distance');
    assert(best == null || bestGap <= maxJumpMetres, 'within one update');
    return best;
  }
}

/// Smooth movement from one reported position to the next.
class Motion {
  /// Creates a [Motion].
  new(this.from, this.to, this.duration, {this.path})
    : assert(!duration.isNegative, 'duration is not negative');

  /// Start of the move.
  final GeoPoint from;

  /// End of the move.
  final GeoPoint to;

  /// Time of the move.
  final Duration duration;

  /// Road of the move, or null.
  final GeoPath? path;

  /// The position after [elapsed], following the road when it is known.
  PathPosition at(Duration elapsed) {
    final double fraction = duration.inMilliseconds == 0
        ? 1.0
        : (elapsed.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
    assert(fraction >= 0, 'time moves forward');
    assert(fraction <= 1, 'never past the target');
    final GeoPath? road = path;
    if (road != null) {
      final double start = road.distanceAlong(from);
      final double end = road.distanceAlong(to, after: start);
      if (end > start) {
        return road.positionAt(start + (end - start) * fraction);
      }
    }
    return PathPosition(
      interpolate(from, to, fraction),
      bearingDegrees(from, to),
    );
  }
}
