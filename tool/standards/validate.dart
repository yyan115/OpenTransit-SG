/// Whether standards.json records every rule in a way that can be trusted.
library;

import '../checks/all.dart';
import 'model.dart';

/// The job of GitHub that runs each kind of check.
const Map<String, String> jobOfKind = {
  'advisory': 'Release build',
  'apk': 'Release build',
  'branches': 'Change size',
  'break': 'Checks',
  'change-description': 'Change size',
  'change-size': 'Change size',
  'code': 'Checks',
  'coverage': 'Checks',
  'fix-test': 'Bug fix test',
  'format': 'Checks',
  'lint': 'Checks',
  'mutation': 'Mutation tests',
  'nightly-gate': 'Nightly result',
  'repeat': 'Reproducible build',
  'ruleset': 'Checks',
};

/// Rules that one check of the code reports under other names.
const Set<String> _reported = {
  'complexity',
  'function-length',
  'nesting',
  'parameters',
};

/// What is wrong with the entries.
///
/// [required] are the jobs a merge needs, [lints] the enabled lint rules and
/// [exists] says whether a fault is in the repository.
List<String> problemsOf(
  Standards standards, {
  required Set<String> required,
  required Set<String> lints,
  required bool Function(String path) exists,
}) {
  final Map<String, int> recorded = {};
  for (final Entry entry in standards.entries) {
    recorded[entry.name] = (recorded[entry.name] ?? 0) + 1;
  }
  final Set<String> listed = standards.rules.toSet();
  return [
    for (final String rule in standards.rules)
      if (recorded[rule] != 1) '$rule needs one entry',
    for (final Entry entry in standards.entries) ...[
      if (!listed.contains(entry.name)) '${entry.name} is not a listed rule',
      ..._fields(entry),
      if (entry.state == 'enforced')
        ..._enforced(entry, required, lints, exists),
    ],
  ];
}

Iterable<String> _fields(Entry entry) sync* {
  for (final key in const ['version', 'text', 'link']) {
    if (entry.fields[key]!.isEmpty) {
      yield '${entry.name} has no $key';
    }
  }
  if (!states.contains(entry.state)) {
    yield '${entry.name} has an unknown state';
  } else if (entry.state != 'enforced' && entry.fields['reason']!.isEmpty) {
    yield '${entry.name} needs a reason';
  }
}

Iterable<String> _enforced(
  Entry entry,
  Set<String> required,
  Set<String> lints,
  bool Function(String path) exists,
) sync* {
  if (entry.checks.isEmpty || entry.checks.length != entry.faults.length) {
    yield '${entry.name} needs a planted fault for each check';
  }
  for (final String fault in entry.faults) {
    if (!exists(fault)) {
      yield '${entry.name} has no fault at $fault';
    }
  }
  for (final String check in entry.checks) {
    final [String kind, ...List<String> rest] = check.split(':');
    final String name = rest.join(':');
    if (!required.contains(jobOfKind[kind])) {
      yield '${entry.name} uses $check, which no required job runs';
    }
    final bool known = switch (kind) {
      'code' => codeChecks.containsKey(name) || _reported.contains(name),
      'lint' => lints.contains(name),
      _ => true,
    };
    if (!known) {
      yield '${entry.name} names the unknown check $check';
    }
  }
}
