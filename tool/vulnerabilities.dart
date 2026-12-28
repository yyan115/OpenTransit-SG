/// Fails when a library of the app has a known weakness.
///
/// Asks the advisory database of GitHub about every Dart package of
/// pubspec.lock and every library of the release build. An advisory that does
/// not apply is listed with its reason in tool/known_weaknesses.json.
library;

import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

import 'gradle.dart';

const String _known = 'tool/known_weaknesses.json';
const String _host = 'api.github.com';
const int _failure = 1;
const int _batch = 40;
const int _page = 100;

/// Name and version of every hosted package of a lock file.
List<String> lockedPackages(String lock) {
  final packages = (loadYaml(lock) as YamlMap)['packages'] as YamlMap;
  return [
    for (final MapEntry<Object?, Object?> entry in packages.entries)
      if ((entry.value! as YamlMap)['source'] == 'hosted')
        '${entry.key}@${(entry.value! as YamlMap)['version']}',
  ];
}

/// Advisories that have no recorded reason.
List<String> unexplained(
  List<Object?> advisories,
  Map<String, Object?> reasons,
) => [
  for (final Object? advisory in advisories)
    if (advisory
        case {
          'ghsa_id': final String id,
          'summary': final String text,
        }
        when !reasons.containsKey(id))
      '$id $text',
];

Future<void> main() async {
  final reasons =
      jsonDecode(File(_known).readAsStringSync()) as Map<String, Object?>;
  final Map<String, List<String>> libraries = {
    'pub': lockedPackages(File('pubspec.lock').readAsStringSync()),
    'maven': [
      for (final Library l in await releaseLibraries())
        '${l.name}@${l.version}',
    ],
  };
  final client = HttpClient();
  final advisories = <Object?>[];
  for (final MapEntry<String, List<String>> set in libraries.entries) {
    for (var i = 0; i < set.value.length; i += _batch) {
      final Iterable<String> part = set.value.skip(i).take(_batch);
      advisories.addAll(await _ask(client, set.key, part.join(',')));
    }
  }
  client.close();
  final List<String> open = unexplained(advisories, reasons);
  final int count = libraries.values.fold(0, (n, set) => n + set.length);
  stdout.writeln(
    [...open, '${open.length} weaknesses in $count libraries'].join('\n'),
  );
  exitCode = open.isEmpty ? 0 : _failure;
}

Future<List<Object?>> _ask(
  HttpClient client,
  String ecosystem,
  String affects,
) async {
  assert(affects.isNotEmpty, 'libraries to ask about');
  final uri = Uri.https(_host, '/advisories', {
    'ecosystem': ecosystem,
    'affects': affects,
    'per_page': '$_page',
  });
  final HttpClientRequest request = await client.getUrl(uri);
  final String? token = Platform.environment['GITHUB_TOKEN'];
  if (token != null && token.isNotEmpty) {
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
  }
  final HttpClientResponse response = await request.close();
  final String body = await response.transform(utf8.decoder).join();
  if (response.statusCode != HttpStatus.ok) {
    throw HttpException('${response.statusCode} $body', uri: uri);
  }
  return jsonDecode(body) as List<Object?>;
}
