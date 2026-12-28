import '../domain/geo.dart';

const int _chunkBits = 5;
const int _continuation = 0x20;
const int _chunkMask = 0x1f;
const int _asciiOffset = 63;
const double _precision = 100000;
const int _maxChunks = 7;

/// Reads the encoded polyline form that keeps the bundled routes small.
List<GeoPoint> decodePolyline(String encoded) {
  final points = <GeoPoint>[];
  var index = 0;
  var latitude = 0;
  var longitude = 0;
  int? next() {
    assert(index >= 0, 'a place in the text');
    assert(index <= encoded.length, 'inside the text');
    var result = 0;
    for (var chunk = 0; chunk < _maxChunks; chunk++) {
      if (index >= encoded.length) {
        return null;
      }
      final int value = encoded.codeUnitAt(index++) - _asciiOffset;
      if (value < 0) {
        return null;
      }
      result |= (value & _chunkMask) << (chunk * _chunkBits);
      if (value < _continuation) {
        return result.isOdd ? ~(result >> 1) : result >> 1;
      }
    }
    return null;
  }

  for (var step = 0; step < encoded.length && index < encoded.length; step++) {
    final int? dLat = next();
    final int? dLon = next();
    if (dLat == null || dLon == null) {
      return const [];
    }
    latitude += dLat;
    longitude += dLon;
    final double lat = latitude / _precision;
    final double lon = longitude / _precision;
    if (lat.abs() > maxLatitude || lon.abs() > maxLongitude) {
      return const [];
    }
    points.add(GeoPoint(lat, lon));
  }
  assert(index == encoded.length, 'all of the text is read');
  assert(points.length <= encoded.length, 'two characters or more a point');
  return points;
}
