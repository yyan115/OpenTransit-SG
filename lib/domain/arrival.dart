import 'geo.dart';

/// How full a bus is.
enum CrowdLevel {
  /// Seats are free.
  seatsAvailable,

  /// Only standing room is free.
  standingAvailable,

  /// Little standing room is left.
  limitedStanding,

  /// Not reported.
  unknown,
}

/// The kind of bus.
enum DeckType {
  /// One deck.
  single,

  /// Two decks.
  double,

  /// One deck with a joint in the middle.
  bendy,

  /// Not reported.
  unknown,
}

/// Where arrival data came from.
/// The bus that is coming.
class VehicleInfo {
  /// Creates a [VehicleInfo].
  const new({
    this.crowd = CrowdLevel.unknown,
    this.deck = DeckType.unknown,
    this.wheelchair = false,
  });

  /// How full the bus is.
  final CrowdLevel crowd;

  /// Kind of bus.
  final DeckType deck;

  /// Whether a wheelchair can board.
  final bool wheelchair;
}

/// The trip that the bus is on.
class Trip {
  /// Creates a [Trip].
  const new(this.service, {this.destinationCode = ''})
    : assert(service.length > 0, 'service is given');

  /// Service number.
  final String service;

  /// Code of the last stop.
  final String destinationCode;
}

/// When the bus is due.
class ArrivalTiming {
  /// Creates an [ArrivalTiming].
  const new(this.eta, {this.monitored = true});

  /// Estimated arrival time.
  final DateTime eta;

  /// False when the time comes from the timetable and not from the bus.
  final bool monitored;
}

/// One coming bus at a stop.
class Arrival {
  /// Creates an [Arrival].
  const new(
    this.trip,
    this.timing, {
    this.vehicle = const VehicleInfo(),
    this.position,
  });

  /// Service and destination.
  final Trip trip;

  /// Arrival time.
  final ArrivalTiming timing;

  /// The bus itself.
  final VehicleInfo vehicle;

  /// Position of the bus, or null.
  final GeoPoint? position;
}

/// The arrivals at one stop at one moment.
class ArrivalBoard {
  /// Creates an [ArrivalBoard].
  new(
    this.stopCode,
    List<Arrival> arrivals, {
    required this.fetchedAt,
  }) : assert(stopCode.isNotEmpty, 'stopCode is given'),
       arrivals = List<Arrival>.unmodifiable(
         <Arrival>[...arrivals]
           ..sort((a, b) => a.timing.eta.compareTo(b.timing.eta)),
       );

  /// Code of the stop.
  final String stopCode;

  /// Arrivals, soonest first.
  final List<Arrival> arrivals;

  /// When the data was asked for.
  final DateTime fetchedAt;

  /// The arrivals of one service.
  List<Arrival> ofService(String service) {
    assert(service.isNotEmpty, 'a service number');
    final List<Arrival> found = [
      for (final arrival in arrivals)
        if (arrival.trip.service == service) arrival,
    ];
    assert(found.length <= arrivals.length, 'a part of the board');
    return found;
  }
}
