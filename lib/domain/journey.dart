import 'schedule.dart';
import 'transit.dart';

/// One ride on one service.
class Leg {
  /// Creates a [Leg].
  const new(this.pattern, this.boardIndex, this.alightIndex)
    : assert(boardIndex >= 0, 'boardIndex is not negative'),
      assert(alightIndex > boardIndex, 'alightIndex is after boardIndex');

  /// The service ridden.
  final ServicePattern pattern;

  /// Position of the boarding stop.
  final int boardIndex;

  /// Position of the stop to get off.
  final int alightIndex;

  /// Service number.
  String get service => pattern.service;

  /// Code of the boarding stop.
  String get boardCode => pattern.stops[boardIndex].stopCode;

  /// Code of the stop to get off.
  String get alightCode => pattern.stops[alightIndex].stopCode;

  /// Stops ridden.
  int get stopCount => alightIndex - boardIndex;

  /// From the first bus times, which LTA publishes for every stop.
  int? get timetableMinutes {
    final int? from = pattern.stops[boardIndex].hours?.weekday?.first;
    final int? to = pattern.stops[alightIndex].hours?.weekday?.first;
    if (from == null || to == null) {
      return null;
    }
    final int minutes = (to - from) % minutesPerDay;
    assert(minutes >= 0, 'travel takes time');
    assert(minutes < minutesPerDay, 'within a day');
    return minutes;
  }
}

/// A trip with its walking.
class Journey {
  /// Creates a [Journey].
  new(this.legs, this.walkMetres)
    : assert(legs.isNotEmpty, 'legs is given'),
      assert(walkMetres >= 0, 'walkMetres is not negative');

  /// The rides of the trip.
  final List<Leg> legs;

  /// Walking in metres.
  final double walkMetres;

  /// Number of changes.
  int get transfers => legs.length - 1;

  /// Stops ridden.
  int get stopCount => legs.fold(0, (sum, leg) => sum + leg.stopCount);

  /// Minutes on the bus from the first bus times.
  int? get timetableMinutes {
    var total = 0;
    for (final Leg leg in legs) {
      final int? minutes = leg.timetableMinutes;
      if (minutes == null) {
        return null;
      }
      total += minutes;
    }
    assert(total >= 0, 'travel takes time');
    assert(legs.isNotEmpty, 'a journey has legs');
    return total;
  }

  /// The services in order.
  String get key => [for (final leg in legs) leg.service].join('>');
}
