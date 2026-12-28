import '../../domain/arrival.dart';
import '../../domain/geo.dart';
import '../../domain/geo_path.dart';
import '../../domain/tracking.dart';
import '../../domain/transit.dart';

/// Shapes that the map draws, in GeoJSON.
typedef GeoJson = Map<String, Object>;

const double _busLength = 12;
const double _busWidth = 3;
const double _bendyLength = 18;
const double _singleHeight = 3.2;
const double _doubleHeight = 4.4;
const double _half = 2;
const double _quarterTurn = 90;

GeoJson _collection(List<GeoJson> features) => {
  'type': 'FeatureCollection',
  'features': features,
};

GeoJson _feature(String type, Object coordinates, GeoJson properties) => {
  'type': 'Feature',
  'properties': properties,
  'geometry': {'type': type, 'coordinates': coordinates},
};

List<double> _pair(GeoPoint point) => [point.longitude, point.latitude];

/// Stops as points.
GeoJson stopsShape(Iterable<BusStop> stops) => _collection([
  for (final stop in stops)
    _feature('Point', _pair(stop.location), {
      'code': stop.code,
      'name': stop.name,
    }),
]);

/// A route as a line.
GeoJson routeShape(GeoPath? path) => _collection([
  if (path != null)
    _feature('LineString', [for (final p in path.points) _pair(p)], {}),
]);

/// One point.
GeoJson pointShape(GeoPoint? point) => _collection([
  if (point != null) _feature('Point', _pair(point), {}),
]);

/// A bus on the map as a box that faces the way it drives.
class DrawnBus {
  /// Creates a [DrawnBus].
  const new(this.bus, this.at);

  /// The tracked bus.
  final TrackedBus bus;

  /// Where it is drawn.
  final PathPosition at;
}

/// Buses as boxes.
GeoJson busShape(Iterable<DrawnBus> buses) => _collection([
  for (final drawn in buses)
    _feature(
      'Polygon',
      [_footprint(drawn)],
      {
        'id': drawn.bus.id,
        'service': drawn.bus.service,
        'height': _height(drawn.bus.arrival.vehicle.deck),
        'crowd': drawn.bus.arrival.vehicle.crowd.name,
      },
    ),
]);

double _height(DeckType deck) =>
    deck == DeckType.double ? _doubleHeight : _singleHeight;

List<List<double>> _footprint(DrawnBus drawn) {
  final double length = drawn.bus.arrival.vehicle.deck == DeckType.bendy
      ? _bendyLength
      : _busLength;
  final double ahead = drawn.at.bearing;
  final GeoPoint front = offset(drawn.at.point, length / _half, ahead);
  final GeoPoint back = offset(drawn.at.point, -length / _half, ahead);
  final double right = ahead + _quarterTurn;
  final List<GeoPoint> ring = [
    offset(front, -_busWidth / _half, right),
    offset(front, _busWidth / _half, right),
    offset(back, _busWidth / _half, right),
    offset(back, -_busWidth / _half, right),
  ];
  assert(ring.length == _corners, 'a rectangle');
  final List<List<double>> closed = [
    for (final p in ring) _pair(p),
    _pair(ring.first),
  ];
  assert(closed.first.first == closed.last.first, 'a closed ring');
  return closed;
}

const int _corners = 4;
