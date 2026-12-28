/// Orders the stops and joins the road pieces of each bus route relation.
library;

import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/transit.dart';

import 'osm_network.dart';
import 'polyline_encoder.dart';

/// A platform this far from a coded stop counts as that stop.
const double _snapMetres = 40;
const int _minStops = 2;

/// Public bus routes under LTA. Shuttles and tour buses carry other names.
const Set<String> _publicNetworks = {'Land Transport Authority', 'SBS'};

List<Map<String, Object>> patternEntries(
  List<Map<String, Object?>> elements,
  Map<String, List<Object>> stops,
) {
  final index = _Index(elements, stops);
  final List<Map<String, Object?>> relations = [
    for (final element in elements)
      if (element['type'] == 'relation') element,
  ]..sort((a, b) => _relationId(a).compareTo(_relationId(b)));
  final directions = <String, int>{};
  final entries = <Map<String, Object>>[];
  for (final relation in relations) {
    if (!_publicNetworks.contains(tagsOf(relation)['network'])) {
      continue;
    }
    final String service = (tagsOf(relation)['ref'] ?? '').trim();
    final List<String> codes = index.stopCodes(relation);
    if (service.isEmpty || codes.length < _minStops) {
      continue;
    }
    final int direction = (directions[service] ?? 0) + 1;
    directions[service] = direction;
    entries.add({
      's': service,
      'd': direction,
      'stops': codes,
      'path': encodePolyline(index.line(relation)),
    });
  }
  assert(entries.every((e) => (e['stops']! as List).length >= _minStops), 'ok');
  assert(directions.length <= entries.length, 'each service has entries');
  return entries..sort((a, b) {
    final int bySvc = compareServices(a['s']! as String, b['s']! as String);
    return bySvc != 0 ? bySvc : (a['d']! as int) - (b['d']! as int);
  });
}

int _relationId(Map<String, Object?> relation) => relation['id'] as int? ?? 0;

class _Index {
  new(List<Map<String, Object?>> elements, this.stops) {
    for (final element in elements) {
      final Object? id = element['id'];
      if (id is! int) {
        continue;
      }
      if (element['type'] == 'node') {
        nodes[id] = element;
      } else if (element['type'] == 'way') {
        ways[id] = _geometry(element);
      }
    }
    assert(stops.isNotEmpty, 'coded stops');
  }

  final Map<String, List<Object>> stops;
  final Map<int, Map<String, Object?>> nodes = {};
  final Map<int, List<GeoPoint>> ways = {};

  static List<GeoPoint> _geometry(Map<String, Object?> way) {
    final Object? geometry = way['geometry'];
    if (geometry is! List<Object?>) {
      return const [];
    }
    return [
      for (final point in geometry.whereType<Map<String, Object?>>())
        ?centreOf(point),
    ];
  }

  static Iterable<Map<String, Object?>> _members(Map<String, Object?> r) {
    final Object? members = r['members'];
    return members is List<Object?>
        ? members.whereType<Map<String, Object?>>()
        : const [];
  }

  List<String> stopCodes(Map<String, Object?> relation) {
    final codes = <String>[];
    for (final Map<String, Object?> member in _members(relation)) {
      final String role = member['role'] as String? ?? '';
      if (!role.startsWith('platform') && !role.startsWith('stop')) {
        continue;
      }
      final String? code = _code(member);
      if (code != null && (codes.isEmpty || codes.last != code)) {
        codes.add(code);
      }
    }
    assert(codes.every(stops.containsKey), 'known stops');
    assert(codes.every((c) => c.isNotEmpty), 'codes');
    return codes;
  }

  String? _code(Map<String, Object?> member) {
    final Object? id = member['ref'];
    if (member['type'] != 'node' || id is! int) {
      return null;
    }
    final Map<String, Object?>? node = nodes[id];
    if (node == null) {
      return null;
    }
    final Map<String, String> tags = tagsOf(node);
    final String? own = tags['ref'] ?? tags['asset_ref'];
    if (own != null && stops.containsKey(own)) {
      return own;
    }
    final GeoPoint? at = centreOf(node);
    return at == null ? null : _nearest(at);
  }

  String? _nearest(GeoPoint at) {
    String? best;
    double bestGap = _snapMetres;
    for (final List<Object> row in stops.values) {
      final lat = row[row.length - _minStops] as double;
      final lon = row.last as double;
      final double gap = distanceMetres(at, GeoPoint(lat, lon));
      if (gap <= bestGap) {
        best = row.first as String;
        bestGap = gap;
      }
    }
    assert(bestGap >= 0, 'a distance');
    assert(best == null || stops.containsKey(best), 'a known stop');
    return best;
  }

  /// The road pieces in order, each turned to meet the one before.
  List<GeoPoint> line(Map<String, Object?> relation) {
    final List<List<GeoPoint>> pieces = [
      for (final member in _members(relation))
        if (member['type'] == 'way' && (member['role'] as String? ?? '') == '')
          ?ways[member['ref']],
    ];
    final points = <GeoPoint>[];
    for (var i = 0; i < pieces.length; i++) {
      if (pieces[i].isNotEmpty) {
        _append(points, _turned(pieces, i, points));
      }
    }
    assert(pieces.isNotEmpty || points.isEmpty, 'pieces make the line');
    return points;
  }

  static void _append(List<GeoPoint> points, List<GeoPoint> piece) {
    final bool joined = points.isNotEmpty && points.last == piece.first;
    points.addAll(joined ? piece.skip(1) : piece);
  }

  /// The piece turned so that it starts where the line ends.
  static List<GeoPoint> _turned(
    List<List<GeoPoint>> pieces,
    int i,
    List<GeoPoint> points,
  ) {
    final List<GeoPoint> piece = pieces[i];
    final GeoPoint? anchor = points.isEmpty
        ? _startAnchor(pieces, i)
        : points.last;
    final bool backwards =
        anchor != null &&
        distanceMetres(anchor, piece.last) <
            distanceMetres(anchor, piece.first);
    return backwards ? piece.reversed.toList() : piece;
  }

  /// The first piece faces away from the second one.
  static GeoPoint? _startAnchor(List<List<GeoPoint>> pieces, int i) {
    if (i + 1 >= pieces.length || pieces[i + 1].isEmpty) {
      return null;
    }
    final GeoPoint next = pieces[i + 1].first;
    final GeoPoint head = pieces[i].first;
    final GeoPoint tail = pieces[i].last;
    return distanceMetres(head, next) < distanceMetres(tail, next)
        ? tail
        : head;
  }
}
