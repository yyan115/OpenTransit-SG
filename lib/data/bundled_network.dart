import '../domain/failure.dart';
import '../domain/geo.dart';
import '../domain/geo_path.dart';
import '../domain/json.dart';
import '../domain/search.dart';
import '../domain/transit.dart';
import 'lta_parser.dart';
import 'polyline.dart';

/// Stops, routes and places taken from OpenStreetMap when the app was built.
class BundledData {
  /// Creates a [BundledData].
  const new(this.network, this.places, this.date);

  /// Stops and routes.
  final TransitNetwork network;

  /// Named places for search.
  final List<Place> places;

  /// The day the map data was taken.
  final String date;
}

/// Reads the built in stops and routes.
BundledData parseBundle(String text) {
  final Object? json = tryDecodeJson(text);
  if (json is! Json) {
    throw const MalformedData();
  }

  final List<BusStop> stops = [
    for (final row in _rows(json['stops'])) ?_stop(row),
  ];
  final Set<String> known = {for (final stop in stops) stop.code};

  final List<ServicePattern> patterns = [
    for (final entry in objectsOf(json['patterns'])) ?_pattern(entry, known),
  ];
  if (stops.isEmpty || patterns.isEmpty) {
    throw const MalformedData();
  }

  final List<Place> places = [
    for (final row in _rows(json['places'])) ?_place(row),
  ];
  assert(stops.every((s) => s.code.isNotEmpty), 'stops have codes');
  assert(patterns.every((p) => p.stops.isNotEmpty), 'patterns have stops');
  return BundledData(
    TransitNetwork(stops, patterns),
    places,
    textOf(json['date']),
  );
}

Iterable<List<Object?>> _rows(Object? value) =>
    value is List<Object?> ? value.whereType<List<Object?>>() : const [];

const int _stopColumns = 5;
const int _placeColumns = 3;
const int _codeColumn = 0;
const int _nameColumn = 1;
const int _roadColumn = 2;
const int _latitudeColumn = 3;
const int _longitudeColumn = 4;

BusStop? _stop(List<Object?> row) {
  assert(row.isNotEmpty, 'a row');
  assert(row.length <= _stopColumns || row.length > _stopColumns, 'r');
  if (row.length != _stopColumns) {
    return null;
  }

  final String code = textOf(row[_codeColumn]);

  final String name = textOf(row[_nameColumn]);

  final GeoPoint? location = positionOf(
    row[_latitudeColumn],
    row[_longitudeColumn],
  );
  if (code.isEmpty || name.isEmpty || location == null) {
    return null;
  }
  return BusStop(code, name, textOf(row[_roadColumn]), location);
}

Place? _place(List<Object?> row) {
  assert(row.isNotEmpty, 'a row');

  if (row.length != _placeColumns) {
    return null;
  }

  final String name = textOf(row[0]);

  final GeoPoint? location = positionOf(row[1], row[row.length - 1]);
  return name.isEmpty || location == null ? null : Place(name, location);
}

ServicePattern? _pattern(Json entry, Set<String> known) {
  assert(entry.isNotEmpty, 'a pattern entry');
  assert(known.every((code) => code.isNotEmpty), 'codes');
  final String service = textOf(entry['s']);

  final int? direction = wholeOf(entry['d']);
  final Object? codes = entry['stops'];
  if (service.isEmpty || direction == null || direction < 1) {
    return null;
  }
  if (codes is! List<Object?>) {
    return null;
  }

  final List<RouteStop> stops = [
    for (final code in codes)
      if (known.contains(textOf(code))) RouteStop(textOf(code)),
  ];
  if (stops.isEmpty) {
    return null;
  }

  final List<GeoPoint> points = decodePolyline(textOf(entry['path']));
  return ServicePattern(
    service,
    direction,
    stops,
    path: points.length > 1 ? GeoPath(points) : null,
  );
}
