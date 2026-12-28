/// Writes the list of components of a release in the CycloneDX format.
///
/// `dart run tool/sbom.dart <output.json>`
library;

import 'dart:convert';
import 'dart:io';

import 'gradle.dart';
import 'vulnerabilities.dart';

/// The document for the given packages and libraries, the same for the same
/// input.
String sbom(List<String> packages, List<Library> libraries) {
  final List<Map<String, String>> components = [
    for (final String package in packages)
      _component(
        package.split('@').first,
        package.split('@').last,
        'pkg:pub/$package',
      ),
    for (final Library l in libraries)
      _component(
        l.name,
        l.version,
        'pkg:maven/${l.group}/${l.artifact}@${l.version}',
      ),
  ]..sort((a, b) => a['purl']!.compareTo(b['purl']!));
  assert(components.length == packages.length + libraries.length, 'all');
  assert(components.every((c) => c['purl']!.startsWith('pkg:')), 'with ids');
  return const JsonEncoder.withIndent('  ').convert({
    'bomFormat': 'CycloneDX',
    'specVersion': '1.6',
    'version': 1,
    'components': components,
  });
}

Map<String, String> _component(String name, String version, String purl) => {
  'type': 'library',
  'name': name,
  'version': version,
  'purl': purl,
};

Future<void> main(List<String> arguments) async {
  final List<String> packages = lockedPackages(
    File('pubspec.lock').readAsStringSync(),
  );
  File(arguments.single)
      .writeAsStringSync(sbom(packages, await releaseLibraries()));
}
