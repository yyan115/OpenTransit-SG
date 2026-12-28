/// What Gradle resolves for the release build.
library;

import 'dart:io';

/// Where Flutter writes the release APK of 64 bit phones.
const String releaseApk =
    'build/app/outputs/flutter-apk/app-arm64-v8a-release.apk';

final RegExp _line = RegExp(
  r'[+\\]--- ([^:\s]+):([^:\s]+)(?::(\S+))?(?: -> (\S+))?',
);

const int _group = 1;
const int _artifact = 2;
const int _asked = 3;
const int _chosen = 4;

/// One Java or Kotlin library.
class Library {
  /// A library at the version that the build uses.
  const new(this.group, this.artifact, this.version);

  /// Maven group.
  final String group;

  /// Maven artifact.
  final String artifact;

  /// Resolved version.
  final String version;

  /// Group and artifact, the name that advisories use.
  String get name => '$group:$artifact';
}

/// Reads the tree that `gradlew dependencies` prints.
List<Library> parseDependencies(String tree) {
  final found = <String, Library>{};
  for (final String line in tree.split('\n')) {
    final RegExpMatch? match = _line.firstMatch(line);
    if (match == null || line.endsWith('(c)')) {
      continue;
    }
    final String? version = match[_chosen] ?? match[_asked];
    if (version == null || version.startsWith('{')) {
      continue;
    }
    final library = Library(match[_group]!, match[_artifact]!, version);
    found['${library.name}:$version'] = library;
  }
  assert(found.values.every((l) => l.version.isNotEmpty), 'versions');
  assert(found.length <= tree.split('\n').length, 'one for each line at most');
  return found.values.toList();
}

/// The libraries of the release build. Needs the wrapper that a Flutter build
/// writes.
Future<List<Library>> releaseLibraries() async {
  final ProcessResult result = await Process.run('./gradlew', [
    ':app:dependencies',
    '--configuration',
    'releaseRuntimeClasspath',
    '--console=plain',
    '-q',
  ], workingDirectory: 'android');
  if (result.exitCode != 0) {
    throw ProcessException('gradlew', ['dependencies'], '${result.stderr}');
  }
  return parseDependencies(result.stdout as String);
}
