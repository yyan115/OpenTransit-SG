import 'dart:convert';

const String _font = 'NotoSansRegular';
const String _source = 'sg';
const double _labelSize = 13;
const double _roadMinor = 2;
const double _roadMajor = 5;
const double _buildingOpacity = 0.85;
const int _buildingMinZoom = 14;
const int _maxZoom = 15;
const int _styleVersion = 8;

/// Colours of one map theme.
class MapColours {
  /// Creates a [MapColours].
  const new(this.land, this.water, this.park, this.road, this.building);

  /// Light theme colours.
  static const light = MapColours(
    '#f2efe9',
    '#aad3df',
    '#cfe8c3',
    '#ffffff',
    '#d9d0c9',
  );

  /// Dark theme colours.
  static const dark = MapColours(
    '#1f2428',
    '#10324a',
    '#22331f',
    '#4a5158',
    '#3a4046',
  );

  /// Colour of land.
  final String land;

  /// Colour of water.
  final String water;

  /// Colour of parks.
  final String park;

  /// Colour of roads.
  final String road;

  /// Colour of buildings.
  final String building;
}

/// A MapLibre style drawn from the map file on the phone.
String mapStyle(String tilesPath, MapColours colours, String text) {
  assert(tilesPath.startsWith('/'), 'a file on the phone');
  assert(text.startsWith('#'), 'a colour');
  return jsonEncode({
    'version': _styleVersion,
    'glyphs':
        'asset://flutter_assets/assets/map/glyphs/{fontstack}/{range}.pbf',
    'sources': {
      _source: {'type': 'vector', 'url': 'pmtiles://file://$tilesPath'},
    },
    'layers': [
      {
        'id': 'background',
        'type': 'background',
        'paint': {'background-color': colours.land},
      },
      _fill('water', 'water', colours.water),
      _fill('park', 'landuse', colours.park),
      _roads('roads-minor', colours.road, _roadMinor, ['minor_road', 'path']),
      _roads('roads-major', colours.road, _roadMajor, [
        'highway',
        'major_road',
      ]),
      _buildings(colours.building),
      _labels(text, colours.land),
    ],
  });
}

Map<String, Object> _fill(String id, String layer, String colour) => {
  'id': id,
  'type': 'fill',
  'source': _source,
  'source-layer': layer,
  'paint': {'fill-color': colour},
};

Map<String, Object> _roads(
  String id,
  String colour,
  double width,
  List<String> kinds,
) => {
  'id': id,
  'type': 'line',
  'source': _source,
  'source-layer': 'roads',
  'filter': ['in', 'kind', ...kinds],
  'paint': {'line-color': colour, 'line-width': width},
};

Map<String, Object> _buildings(String colour) => {
  'id': 'buildings',
  'type': 'fill-extrusion',
  'source': _source,
  'source-layer': 'buildings',
  'minzoom': _buildingMinZoom,
  'paint': {
    'fill-extrusion-color': colour,
    'fill-extrusion-height': [
      'coalesce',
      ['get', 'height'],
      _roadMajor,
    ],
    'fill-extrusion-opacity': _buildingOpacity,
  },
};

Map<String, Object> _labels(String colour, String halo) => {
  'id': 'places',
  'type': 'symbol',
  'source': _source,
  'source-layer': 'places',
  'maxzoom': _maxZoom,
  'layout': {
    'text-field': ['get', 'name'],
    'text-font': [_font],
    'text-size': _labelSize,
  },
  'paint': {
    'text-color': colour,
    'text-halo-color': halo,
    'text-halo-width': 1,
  },
};
