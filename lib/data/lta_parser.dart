import '../domain/arrival.dart';
import '../domain/geo.dart';
import '../domain/notice.dart';
import '../domain/schedule.dart';
import '../domain/transit.dart';

/// Readers of LTA answers. A broken entry is left out, not guessed.
typedef Json = Map<String, Object?>;

const List<String> _busKeys = ['NextBus', 'NextBus2', 'NextBus3'];

const Map<String, CrowdLevel> _crowd = {
  'SEA': CrowdLevel.seatsAvailable,
  'SDA': CrowdLevel.standingAvailable,
  'LSD': CrowdLevel.limitedStanding,
};

const Map<String, DeckType> _decks = {
  'SD': DeckType.single,
  'DD': DeckType.double,
  'BD': DeckType.bendy,
};

/// The text of a value, or empty.
String textOf(Object? value) => value is String ? value.trim() : '';

/// The number in a value, or null.
double? numberOf(Object? value) {
  final double? read = value is num
      ? value.toDouble()
      : double.tryParse(textOf(value));
  final double? result = read != null && read.isFinite ? read : null;
  assert(result == null || result.isFinite, 'finite or nothing');
  assert(value is! int || result != null, 'whole numbers are numbers');
  return result;
}

/// The whole number in a value, or null.
int? wholeOf(Object? value) {
  final int? result = value is int ? value : int.tryParse(textOf(value));
  assert(result == null || value != null, 'a number comes from a value');
  assert(value is! int || result == value, 'whole numbers are kept');
  return result;
}

/// The objects in a list.
Iterable<Json> objectsOf(Object? value) =>
    value is List<Object?> ? value.whereType<Json>() : const [];

/// Null for a position LTA does not know, which it sends as zero.
GeoPoint? positionOf(Object? latitude, Object? longitude) {
  final double? lat = numberOf(latitude);
  final double? lon = numberOf(longitude);
  if (lat == null || lon == null || (lat == 0 && lon == 0)) {
    return null;
  }
  if (lat.abs() > maxLatitude || lon.abs() > maxLongitude) {
    return null;
  }
  assert(lat.isFinite, 'a latitude');
  assert(lon.isFinite, 'a longitude');
  return GeoPoint(lat, lon);
}

/// Reads a Bus Arrival answer.
ArrivalBoard parseBoard(Json json, String stopCode, DateTime now) {
  assert(stopCode.isNotEmpty, 'a stop code');

  final List<Arrival> arrivals = [
    for (final service in objectsOf(json['Services']))
      for (final key in _busKeys) ?_arrival(service, service[key]),
  ];
  assert(
    arrivals.every((a) => a.trip.service.isNotEmpty),
    'named services only',
  );
  return ArrivalBoard(stopCode, arrivals, fetchedAt: now);
}

Arrival? _arrival(Json service, Object? bus) {
  assert(service.isNotEmpty, 'a service entry');
  if (bus is! Json) {
    return null;
  }
  final String number = textOf(service['ServiceNo']);

  final DateTime? eta = DateTime.tryParse(textOf(bus['EstimatedArrival']));
  if (number.isEmpty || eta == null) {
    return null;
  }
  assert(
    eta.isUtc || !textOf(bus['EstimatedArrival']).contains('+'),
    'the offset is applied',
  );
  return Arrival(
    Trip(
      number,
      destinationCode: textOf(bus['DestinationCode']),
    ),
    ArrivalTiming(eta, monitored: wholeOf(bus['Monitored']) == 1),
    vehicle: VehicleInfo(
      crowd: _crowd[textOf(bus['Load'])] ?? CrowdLevel.unknown,
      deck: _decks[textOf(bus['Type'])] ?? DeckType.unknown,
      wheelchair: textOf(bus['Feature']) == 'WAB',
    ),
    position: positionOf(bus['Latitude'], bus['Longitude']),
  );
}

/// Reads a list of bus stops.
List<BusStop> parseStops(Iterable<Json> entries) => [
  for (final entry in entries) ?_stop(entry),
];

BusStop? _stop(Json entry) {
  final String code = textOf(entry['BusStopCode']);

  final GeoPoint? location = positionOf(entry['Latitude'], entry['Longitude']);
  if (code.isEmpty || location == null) {
    return null;
  }
  assert(!code.contains(' '), 'a stop code is one word');
  assert(location.latitude != 0 || location.longitude != 0, 'a known place');
  final String name = textOf(entry['Description']);
  return BusStop(
    code,
    name.isEmpty ? code : name,
    textOf(entry['RoadName']),
    location,
  );
}

/// Route entries grouped into patterns in stop order.
List<ServicePattern> parsePatterns(Iterable<Json> entries) {
  final groups = <(String, int), List<(int, RouteStop)>>{};
  for (final entry in entries) {
    final ((String, int), (int, RouteStop))? row = _routeRow(entry);
    if (row != null) {
      groups.putIfAbsent(row.$1, () => []).add(row.$2);
    }
  }
  assert(groups.values.every((g) => g.isNotEmpty), 'no empty group');

  final List<ServicePattern> patterns = [
    for (final group in groups.entries)
      ServicePattern(group.key.$1, group.key.$2, [
        for (final (_, stop) in group.value..sort((a, b) => a.$1 - b.$1)) stop,
      ]),
  ];
  assert(patterns.length == groups.length, 'one pattern for each group');
  return patterns;
}

/// One stop of a route with its service, direction and place in order.
((String, int), (int, RouteStop))? _routeRow(Json entry) {
  final String service = textOf(entry['ServiceNo']);
  final int? direction = wholeOf(entry['Direction']);
  final int? sequence = wholeOf(entry['StopSequence']);
  final String code = textOf(entry['BusStopCode']);
  if (service.isEmpty || code.isEmpty || sequence == null) {
    return null;
  }
  if (direction == null || direction < 1) {
    return null;
  }
  assert(direction <= _directions, 'LTA numbers two directions');
  assert(sequence >= 0, 'a place in the route');
  return (
    (service, direction),
    (sequence, RouteStop(code, hours: _week(entry))),
  );
}

WeekHours _week(Json entry) => WeekHours(
  _hours(entry, 'WD'),
  _hours(entry, 'SAT'),
  _hours(entry, 'SUN'),
);

OperatingHours? _hours(Json entry, String day) {
  assert(_dayFields.contains(day), 'a day type of LTA');
  assert(entry.containsKey('ServiceNo'), 'a route entry');
  final int? first = parseHhmm(textOf(entry['${day}_FirstBus']));

  final int? last = parseHhmm(textOf(entry['${day}_LastBus']));
  return first == null || last == null ? null : OperatingHours(first, last);
}

/// Reads dispatch intervals.
Map<String, Frequency> parseFrequencies(Iterable<Json> entries) => {
  for (final entry in entries)
    if (textOf(entry['ServiceNo']).isNotEmpty)
      textOf(entry['ServiceNo']): Frequency(
        textOf(entry['AM_Peak_Freq']),
        textOf(entry['AM_Offpeak_Freq']),
        textOf(entry['PM_Peak_Freq']),
        textOf(entry['PM_Offpeak_Freq']),
      ),
};

const int _disrupted = 2;
const int _trainLines = 9;
const int _directions = 2;
const Set<String> _dayFields = {'WD', 'SAT', 'SUN'};

/// Reads train disruptions.
List<ServiceNotice> parseTrainNotices(Json json) {
  final Object? value = json['value'];
  if (value is! Json || wholeOf(value['Status']) != _disrupted) {
    return const [];
  }
  final String messages = [
    for (final message in objectsOf(value['Message']))
      textOf(message['Content']),
  ].where((text) => text.isNotEmpty).join('\n');
  final Iterable<String> lines = {
    for (final part in objectsOf(value['AffectedSegments']))
      textOf(part['Line']),
  }.where((line) => line.isNotEmpty);
  assert(lines.length <= _trainLines, 'one entry for each line');
  return [
    ServiceNotice(
      NoticeKind.train,
      lines.isEmpty ? 'MRT' : lines.join(' '),
      messages,
    ),
  ];
}

/// Flood alerts that are not cancelled and not over.
List<ServiceNotice> parseFloodNotices(Json json, DateTime now) {
  final notices = <ServiceNotice>[];
  for (final Json entry in objectsOf(json['value'])) {
    final DateTime? expires = DateTime.tryParse(textOf(entry['expires']));
    final bool over = expires != null && !expires.isAfter(now);
    if (over || textOf(entry['msgType']) == 'Cancel') {
      continue;
    }
    final String title = textOf(entry['headline']);
    if (title.isEmpty) {
      continue;
    }
    notices.add(
      ServiceNotice(NoticeKind.flood, title, textOf(entry['description'])),
    );
  }
  assert(notices.every((n) => n.kind == NoticeKind.flood), 'floods only');
  assert(notices.every((n) => n.title.isNotEmpty), 'titled');
  return notices;
}
