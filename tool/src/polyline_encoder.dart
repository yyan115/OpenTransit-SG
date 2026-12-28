/// The encoded polyline form, read by lib/data/polyline.dart.
library;

import 'package:opentransit_sg/domain/geo.dart';

const int _chunkBits = 5;
const int _continuation = 0x20;
const int _chunkMask = 0x1f;
const int _asciiOffset = 63;
const double _precision = 100000;
const int _maxChunks = 7;

String encodePolyline(List<GeoPoint> points) {
  final buffer = StringBuffer();
  var latitude = 0;
  var longitude = 0;
  for (final point in points) {
    final int lat = (point.latitude * _precision).round();
    final int lon = (point.longitude * _precision).round();
    _write(buffer, lat - latitude);
    _write(buffer, lon - longitude);
    latitude = lat;
    longitude = lon;
  }
  assert(points.isEmpty == buffer.isEmpty, 'points become text');
  assert(buffer.length >= points.length, 'two characters or more a point');
  return buffer.toString();
}

void _write(StringBuffer buffer, int value) {
  int rest = value < 0 ? ~(value << 1) : value << 1;
  assert(rest >= 0, 'a positive form');
  for (var i = 0; rest >= _continuation && i < _maxChunks; i++) {
    buffer.writeCharCode(
      (_continuation | (rest & _chunkMask)) + _asciiOffset,
    );
    rest >>= _chunkBits;
  }
  assert(rest < _continuation, 'the last chunk');
  buffer.writeCharCode(rest + _asciiOffset);
}
