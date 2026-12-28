/// Fails unless every rule of every listed standard is recorded and each
/// enforced rule names a check that a merge needs and a planted fault.
///
/// `dart run tool/standards.dart [standards.json]`
library;

import 'dart:io';

import 'standards/model.dart';
import 'standards/validate.dart';

const int _failure = 1;

/// The jobs that a merge needs.
Set<String> requiredJobs() =>
    File('.github/required-checks.txt')
        .readAsLinesSync()
        .where((line) => line.isNotEmpty)
        .toSet();

/// The lint rules that are on.
Set<String> enabledLints() => {
  for (final RegExpMatch match in RegExp(
    '^ +([a-zA-Z0-9_]+): true',
    multiLine: true,
  ).allMatches(File('analysis_options.yaml').readAsStringSync()))
    match[1]!,
};

void main(List<String> arguments) {
  final standards = Standards.parse(
    File(arguments.firstOrNull ?? 'standards.json').readAsStringSync(),
  );
  final List<String> problems = problemsOf(
    standards,
    required: requiredJobs(),
    lints: enabledLints(),
    exists: (path) =>
        FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound,
  );
  final Map<String, int> counts = {};
  for (final Entry entry in standards.entries) {
    counts[entry.state] = (counts[entry.state] ?? 0) + 1;
  }
  stdout.writeln(
    [
      ...problems,
      '${standards.entries.length} rules, $counts',
      '${problems.length} problems in the standards',
    ].join('\n'),
  );
  exitCode = problems.isEmpty ? 0 : _failure;
}
