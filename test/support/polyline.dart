/// Writes points in the line format, so that tests can make their input.
String encodeLine(List<(double, double)> points) {
  final out = StringBuffer();
  var latitude = 0;
  var longitude = 0;
  for (final (double lat, double lon) in points) {
    final int nextLatitude = (lat * _scale).round();
    final int nextLongitude = (lon * _scale).round();
    _number(out, nextLatitude - latitude);
    _number(out, nextLongitude - longitude);
    latitude = nextLatitude;
    longitude = nextLongitude;
  }
  return out.toString();
}

const int _scale = 100000;
const int _more = 32;
const int _ascii = 63;
const int _bits = 5;
const int _longest = 7;

void _number(StringBuffer out, int value) {
  int rest = value < 0 ? ~(value << 1) : value << 1;
  for (var i = 0; i < _longest && rest >= _more; i++) {
    out.writeCharCode((_more | (rest % _more)) + _ascii);
    rest >>= _bits;
  }
  out.writeCharCode(rest + _ascii);
}
