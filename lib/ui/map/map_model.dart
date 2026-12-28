import 'package:flutter/foundation.dart';

import '../../domain/arrival.dart';
import '../../domain/geo_path.dart';
import '../../domain/ports.dart';
import '../../domain/tracking.dart';
import '../../domain/transit.dart';
import '../board_model.dart';
import 'map_geojson.dart';

/// A bus on its way from one reported position to the next.
class _Moving {
  new(this.bus, this.motion, this.start);

  final TrackedBus bus;
  final Motion motion;
  final DateTime start;
}

/// What the map shows. The chosen stop, its coming buses and the bus that
/// the camera follows.
class MapModel extends ChangeNotifier {
  /// Creates a [MapModel].
  new(this.network, {this.clock = DateTime.now});

  /// Stops and routes.
  final TransitNetwork network;

  /// The current time.
  final Clock clock;

  /// Chosen stop.
  String? stop;

  /// Chosen service.
  String? service;

  /// Bus that the camera follows.
  int? followed;
  var _tracker = VehicleTracker();
  final Map<int, _Moving> _motions = {};

  /// The buses now tracked.
  List<TrackedBus> get buses => _tracker.buses;

  /// Chooses a stop and a service.
  void select(String? stopCode, {String? route}) {
    if (stopCode != stop) {
      _tracker = VehicleTracker();
      _motions.clear();
      followed = null;
    }
    stop = stopCode;
    service = route;
    assert(followed == null || buses.isNotEmpty, 'follow needs buses');
    assert(stop == stopCode, 'selected');
    notifyListeners();
  }

  /// Follows a bus, or none with null.
  void follow(int? id) {
    assert(id == null || id >= 0, 'a bus number');
    assert(followed == null || followed! >= 0, 'a bus number');
    followed = id;
    service = id == null
        ? service
        : buses.where((b) => b.id == id).firstOrNull?.service ?? service;
    notifyListeners();
  }

  /// Takes new arrivals.
  void onBoard(ArrivalBoard board) {
    if (board.stopCode != stop) {
      return;
    }
    final DateTime now = clock();
    final Map<int, PathPosition> before = {
      for (final entry in _motions.entries)
        entry.key: _positionOf(entry.value, now),
    };
    for (final TrackedBus bus in _tracker.update(board)) {
      _motions[bus.id] = _Moving(
        bus,
        Motion(
          before[bus.id]?.point ?? bus.position,
          bus.position,
          refreshInterval,
          path: pathOf(bus.service),
        ),
        now,
      );
    }
    _motions.removeWhere((id, _) => !buses.any((b) => b.id == id));
    if (!buses.any((b) => b.id == followed)) {
      followed = null;
    }
    assert(_motions.length == buses.length, 'each bus moves');
    assert(followed == null || _motions.containsKey(followed), 'followed');
    notifyListeners();
  }

  /// The road of a service through the chosen stop.
  GeoPath? pathOf(String? name) {
    assert(name == null || name.isNotEmpty, 'a service');
    assert(network.patterns.isNotEmpty || network.stops.isEmpty, 'routes');
    if (name == null) {
      return null;
    }
    final String? here = stop;
    final Iterable<ServicePattern> patterns = here == null
        ? network.patternsOf(name)
        : network.patternsAt(here).where((p) => p.service == name);
    return patterns.firstOrNull?.path;
  }

  PathPosition _positionOf(_Moving moving, DateTime now) {
    assert(!now.isBefore(moving.start), 'time moves forward');
    assert(moving.motion.duration == refreshInterval, 'one update');
    return moving.motion.at(now.difference(moving.start));
  }

  /// Buses at a time.
  List<DrawnBus> drawn(DateTime now) => [
    for (final moving in _motions.values)
      DrawnBus(moving.bus, _positionOf(moving, now)),
  ];

  /// Position of the followed bus.
  PathPosition? followedAt(DateTime now) {
    assert(_motions.length == buses.length, 'each bus moves');
    assert(followed == null || followed! >= 0, 'a bus number');
    final _Moving? moving = _motions[followed];
    return moving == null ? null : _positionOf(moving, now);
  }
}
