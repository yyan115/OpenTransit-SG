/// Turns OpenStreetMap elements into the stops, patterns and places of the app.
library;

import 'package:opentransit_sg/domain/geo.dart';

import 'osm_patterns.dart';

/// Position of a node or the centre of a way or relation.
GeoPoint? centreOf(Map<String, Object?> element) {
  final Object? centre = element['center'];
  final Map<String, Object?> source = centre is Map<String, Object?>
      ? centre
      : element;
  final Object? lat = source['lat'];
  final Object? lon = source['lon'];
  if (lat is! num || lon is! num) {
    return null;
  }
  assert(lat.abs() <= maxLatitude, 'a latitude');
  assert(lon.abs() <= maxLongitude, 'a longitude');
  return GeoPoint(lat.toDouble(), lon.toDouble());
}

Map<String, String> tagsOf(Map<String, Object?> element) {
  final Object? tags = element['tags'];
  if (tags is! Map<String, Object?>) {
    return const {};
  }
  return {
    for (final entry in tags.entries)
      if (entry.value is String) entry.key: entry.value! as String,
  };
}

final RegExp _stopCode = RegExp(r'^\d{5}$');
const int _decimals = 6;

double _rounded(double value) => double.parse(value.toStringAsFixed(_decimals));

/// Bus stops that carry an LTA stop code.
Map<String, List<Object>> stopRows(Iterable<Map<String, Object?>> elements) {
  final rows = <String, List<Object>>{};
  for (final element in elements) {
    final Map<String, String> tags = tagsOf(element);
    final String? code = tags['ref'] ?? tags['asset_ref'];
    final GeoPoint? at = centreOf(element);
    if (code == null || at == null || !_stopCode.hasMatch(code)) {
      continue;
    }
    if (tags['highway'] != 'bus_stop' && tags['public_transport'] == null) {
      continue;
    }
    rows[code] = [
      code,
      tags['name'] ?? code,
      tags['addr:street'] ?? '',
      _rounded(at.latitude),
      _rounded(at.longitude),
    ];
  }
  assert(rows.keys.every(_stopCode.hasMatch), 'five digit codes');
  assert(rows.values.every((r) => r.length == stopColumns), 'full rows');
  return rows;
}

const int stopColumns = 5;

List<List<Object>> placeRows(Iterable<Map<String, Object?>> elements) {
  final rows = <String, List<Object>>{};
  for (final element in elements) {
    final Map<String, String> tags = tagsOf(element);
    final String? name = tags['name:en'] ?? tags['name'];
    final GeoPoint? at = centreOf(element);
    if (name == null || name.isEmpty || at == null) {
      continue;
    }
    final List<Object> _ = rows.putIfAbsent(
      name,
      () => [name, _rounded(at.latitude), _rounded(at.longitude)],
    );
  }
  final List<String> names = rows.keys.toList()..sort();
  assert(names.every((n) => n.isNotEmpty), 'named places');
  assert(names.length == rows.length, 'one row for each name');
  return [for (final name in names) rows[name]!];
}

Map<String, Object> buildNetwork(
  List<Object?> routes,
  List<Object?> places,
  DateTime now,
) {
  final List<Map<String, Object?>> elements = routes
      .whereType<Map<String, Object?>>()
      .toList();
  final Map<String, List<Object>> stops = stopRows(elements);
  final List<Map<String, Object>> patterns = patternEntries(elements, stops);
  final used = <String>{
    for (final pattern in patterns)
      ...(pattern['stops']! as List<Object?>).cast<String>(),
  };
  assert(used.every(stops.containsKey), 'patterns use known stops');
  assert(patterns.isNotEmpty, 'there are bus routes');
  final List<String> codes = used.toList()..sort();
  return {
    'date': now.toIso8601String().substring(0, _dateLength),
    'stops': [for (final code in codes) stops[code]!],
    'patterns': patterns,
    'places': placeRows(places.whereType<Map<String, Object?>>()),
  };
}

const int _dateLength = 10;
