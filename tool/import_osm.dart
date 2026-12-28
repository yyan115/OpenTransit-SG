/// Builds assets/data/network.json from OpenStreetMap.
///
/// Run with `dart run tool/import_osm.dart`. The data is under the Open Database
/// Licence, so the app credits OpenStreetMap contributors.
library;

import 'dart:convert';
import 'dart:io';

import 'src/osm_network.dart';

const String _server = 'https://overpass-api.de/api/interpreter';
const String _output = 'assets/data/network.json';
const String _area = 'area["ISO3166-1"="SG"][admin_level=2]->.sg;';
const Duration _limit = Duration(minutes: 5);
const int _ok = 200;

const String _routes =
    '[out:json][timeout:240]; $_area '
    'relation["route"="bus"](area.sg)->.r; .r out body; '
    'way(r.r); out geom; node(r.r); out body; '
    'node["highway"="bus_stop"](area.sg); out body;';

const String _places =
    '[out:json][timeout:240]; $_area ( '
    r'nwr["place"~"^(town|suburb|quarter|neighbourhood)$"]["name"](area.sg); '
    'nwr["railway"="station"]["name"](area.sg); '
    'nwr["shop"="mall"]["name"](area.sg); '
    r'nwr["amenity"~"^(hospital|university|college)$"]["name"](area.sg); '
    'nwr["amenity"="bus_station"]["name"](area.sg); '
    r'nwr["tourism"~"^(attraction|museum|zoo)$"]["name"](area.sg); '
    '); out center tags;';

Future<void> main() async {
  final List<Object?> routes = await _query(_routes);
  final List<Object?> places = await _query(_places);
  final Map<String, Object> network = buildNetwork(
    routes,
    places,
    DateTime.now().toUtc(),
  );
  final file = File(_output)..createSync(recursive: true);
  await file.writeAsString('${jsonEncode(network)}\n');
  stdout.writeln(
    'stops ${(network['stops']! as List<Object?>).length}, '
    'patterns ${(network['patterns']! as List<Object?>).length}, '
    'places ${(network['places']! as List<Object?>).length}',
  );
}

Future<List<Object?>> _query(String query) async {
  assert(query.startsWith('[out:json]'), 'a JSON query');
  final client = HttpClient()..userAgent = 'opentransit-import';
  try {
    final HttpClientRequest request = await client.postUrl(
      Uri.parse(_server),
    );
    request
      ..headers.contentType = ContentType(
        'application',
        'x-www-form-urlencoded',
      )
      ..write('data=${Uri.encodeQueryComponent(query)}');
    final HttpClientResponse response = await request.close().timeout(_limit);
    if (response.statusCode != _ok) {
      throw HttpException('Overpass answered ${response.statusCode}');
    }
    final Object? decoded = jsonDecode(
      await response.transform(utf8.decoder).join(),
    );
    final Object? elements = decoded is Map<String, Object?>
        ? decoded['elements']
        : null;
    assert(elements is List<Object?>, 'a list of elements');
    return elements! as List<Object?>;
  } finally {
    client.close();
  }
}
