import 'geo.dart';
import 'geo_path.dart';
import 'schedule.dart';

/// A bus stop.
class BusStop {
  /// Creates a [BusStop].
  const new(this.code, this.name, this.road, this.location)
    : assert(code.length > 0, 'code is given'),
      assert(name.length > 0, 'name is given');

  /// Code of the stop.
  final String code;

  /// Name of the stop.
  final String name;

  /// Road the stop is on.
  final String road;

  /// Where it is.
  final GeoPoint location;
}

/// One stop of a service pattern.
class RouteStop {
  /// Creates a [RouteStop].
  const new(this.stopCode, {this.hours})
    : assert(stopCode != '', 'a stop code');

  /// Code of the stop.
  final String stopCode;

  /// First and last bus.
  final WeekHours? hours;
}

/// One direction of a service.
class ServicePattern {
  /// Creates a [ServicePattern].
  new(this.service, this.direction, this.stops, {this.path})
    : assert(service.isNotEmpty, 'service is given'),
      assert(direction > 0, 'direction is positive'),
      assert(stops.isNotEmpty, 'a pattern has stops');

  /// Service number.
  final String service;

  /// Direction of the service.
  final int direction;

  /// Stops by code.
  final List<RouteStop> stops;

  /// Road of the move, or null.
  final GeoPath? path;

  /// Code of the last stop.
  String get destinationCode => stops.last.stopCode;

  /// Position of a stop, searching from [from].
  int indexOf(String stopCode, {int from = 0}) {
    assert(stopCode.isNotEmpty, 'a stop code');
    assert(from >= 0, 'an index');
    for (var i = from; i < stops.length; i++) {
      if (stops[i].stopCode == stopCode) {
        return i;
      }
    }
    return notFound;
  }
}

/// Result when a stop is not in the pattern.
const int notFound = -1;

/// Dispatch intervals in minutes, as text such as "8-12".
class Frequency {
  /// Creates a [Frequency].
  const new(this.amPeak, this.amOffPeak, this.pmPeak, this.pmOffPeak);

  /// Morning peak interval.
  final String amPeak;

  /// Daytime interval.
  final String amOffPeak;

  /// Evening peak interval.
  final String pmPeak;

  /// Night interval.
  final String pmOffPeak;

  /// The interval in the period of LTA that holds [time].
  String at(DateTime time) {
    final int minute = minuteOfDay(time);
    assert(minute >= 0, 'a minute of the day');
    assert(minute < minutesPerDay, 'a minute of the day');
    if (minute < _morningPeakStart) {
      return pmOffPeak;
    }
    if (minute <= _morningPeakEnd) {
      return amPeak;
    }
    if (minute < _eveningPeakStart) {
      return amOffPeak;
    }
    return minute <= _eveningPeakEnd ? pmPeak : pmOffPeak;
  }

  static const int _morningPeakStart = 390;
  static const int _morningPeakEnd = 510;
  static const int _eveningPeakStart = 1020;
  static const int _eveningPeakEnd = 1140;
}

/// Stops and services with their indexes.
class TransitNetwork {
  /// Creates a [TransitNetwork].
  new(
    Iterable<BusStop> stops,
    this.patterns, {
    this.frequencies = const {},
  }) : assert(
         patterns.every((p) => p.stops.isNotEmpty),
         'no pattern without stops',
       ),
       stops = {for (final stop in stops) stop.code: stop},
       _byStop = _index(patterns);

  /// Stops by code.
  final Map<String, BusStop> stops;

  /// All directions of all services.
  final List<ServicePattern> patterns;

  /// Dispatch intervals by service.
  final Map<String, Frequency> frequencies;
  final Map<String, List<ServicePattern>> _byStop;

  static Map<String, List<ServicePattern>> _index(List<ServicePattern> all) {
    final result = <String, List<ServicePattern>>{};
    for (final pattern in all) {
      for (final String code in {for (final s in pattern.stops) s.stopCode}) {
        result.putIfAbsent(code, () => []).add(pattern);
      }
    }
    assert(result.values.every((list) => list.isNotEmpty), 'no empty entry');
    assert(all.isNotEmpty || result.isEmpty, 'entries come from patterns');
    return result;
  }

  /// Patterns that stop at a stop.
  List<ServicePattern> patternsAt(String stopCode) =>
      _byStop[stopCode] ?? const [];

  /// Patterns of a service.
  List<ServicePattern> patternsOf(String service) => [
    for (final pattern in patterns)
      if (pattern.service == service) pattern,
  ];

  /// Service numbers at a stop in natural order.
  List<String> servicesAt(String stopCode) {
    assert(stopCode.isNotEmpty, 'a stop code');
    assert(
      patterns.length >= patternsAt(stopCode).length,
      'patterns of the network',
    );
    final List<String> names = {
      for (final p in patternsAt(stopCode)) p.service,
    }.toList()..sort(compareServices);
    return names;
  }

  /// Stops within [radius] metres of [point], nearest first.
  List<BusStop> stopsNear(GeoPoint point, {double? radius, int? limit}) {
    assert(radius == null || radius >= 0, 'a radius');
    assert(limit == null || limit >= 0, 'a limit');
    final distances = <BusStop, double>{};
    for (final BusStop stop in stops.values) {
      final double distance = distanceMetres(point, stop.location);
      if (radius == null || distance <= radius) {
        distances[stop] = distance;
      }
    }
    final List<BusStop> found = distances.keys.toList()
      ..sort((a, b) => distances[a]!.compareTo(distances[b]!));
    return limit == null ? found : found.take(limit).toList();
  }
}

final RegExp _digits = RegExp(r'^\d+');

/// Orders 2 before 10 and 10 before 10e.
int compareServices(String a, String b) {
  assert(a.isNotEmpty, 'a service number');
  assert(b.isNotEmpty, 'a service number');
  final int? numberA = int.tryParse(_digits.stringMatch(a) ?? '');
  final int? numberB = int.tryParse(_digits.stringMatch(b) ?? '');
  if (numberA == null && numberB == null) {
    return a.compareTo(b);
  }
  if (numberA == null) {
    return 1;
  }
  if (numberB == null) {
    return -1;
  }
  final int byNumber = numberA.compareTo(numberB);
  return byNumber != 0 ? byNumber : a.compareTo(b);
}
