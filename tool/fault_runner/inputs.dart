/// Plants the faults of the checks that read a list or a report.
library;

import 'dart:convert';
import 'dart:io';

import '../apk.dart';
import '../coverage.dart';
import '../gradle.dart';
import '../repeat_build.dart';
import '../ruleset.dart';
import '../vulnerabilities.dart';

List<String> _lines(String path) => [
  for (final String line in File(path).readAsLinesSync())
    if (line.isNotEmpty) line,
];

/// Whether the two builds that the lines stand for are told apart.
bool _differ(String path) {
  final Directory folder = Directory.systemTemp.createTempSync('repeat');
  final List<String> builds = _lines(path);
  final first = File('${folder.path}/first')..writeAsStringSync(builds.first);
  final second = File('${folder.path}/second')..writeAsStringSync(builds.last);
  final bool same = sameBytes(first, second);
  folder.deleteSync(recursive: true);
  return !same;
}

/// Whether the check reports the fault. Null for a check that reads no input.
bool? caughtByInput(String check, String fault) => switch (check) {
  'coverage' => missedIn(File(fault).readAsLinesSync()).isNotEmpty,
  'apk:permission' => extraPermissions(
    File(fault).readAsStringSync(),
  ).isNotEmpty,
  'apk:library' => bannedLibraries(
    parseDependencies(File(fault).readAsStringSync()),
  ).isNotEmpty,
  'apk:classes' => bannedClasses(_lines(fault)).isNotEmpty,
  'apk:size' => tooLarge(
    int.parse(_lines(fault).single.split(' ').first),
    int.parse(_lines(fault).single.split(' ').last),
  ).isNotEmpty,
  'advisory' => unexplained(
    jsonDecode(File(fault).readAsStringSync()) as List<Object?>,
    const {},
  ).isNotEmpty,
  'repeat' => _differ(fault),
  'ruleset' => rulesetProblems(
    jsonDecode(File(fault).readAsStringSync()) as List<Object?>,
    const ['Checks'],
  ).isNotEmpty,
  _ => null,
};
