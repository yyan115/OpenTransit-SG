/// Fails unless the main branch is locked for everyone.
///
/// `dart run tool/ruleset.dart` asks GitHub for the rules of main. With a
/// file as argument it reads the rules from the file.
library;

import 'dart:convert';
import 'dart:io';

const String _repository = 'yyan115/OpenTransit-SG';
const String _required = '.github/required-checks.txt';
const int _failure = 1;
const Set<String> _types = {
  'deletion',
  'non_fast_forward',
  'pull_request',
  'required_status_checks',
};

/// The names of the checks that a rule asks for.
Set<String> _requiredBy(Object? rule) => {
  if (rule case {
    'parameters': {'required_status_checks': final List<Object?> list},
  })
    for (final Object? check in list)
      if (check case {'context': final String name}) name,
};

/// What the rules of the branch are missing.
List<String> rulesetProblems(List<Object?> rules, List<String> checks) {
  final Map<String, Object?> byType = {
    for (final Object? rule in rules)
      if (rule case {'type': final String type}) type: rule,
  };
  final bool strict = switch (byType['required_status_checks']) {
    {'parameters': {'strict_required_status_checks_policy': true}} => true,
    _ => false,
  };
  final Set<String> required = _requiredBy(byType['required_status_checks']);
  return [
    for (final String type in _types)
      if (!byType.containsKey(type)) 'main has no rule $type',
    if (!strict) 'a branch must be up to date before it is merged',
    for (final String name in checks)
      if (!required.contains(name)) 'the check $name is not required',
  ];
}

Future<void> main(List<String> arguments) async {
  final String answer;
  if (arguments.isEmpty) {
    final ProcessResult asked = await Process.run('gh', [
      'api',
      'repos/$_repository/rules/branches/main',
    ]);
    if (asked.exitCode != 0) {
      stderr.writeln(asked.stderr);
      exitCode = _failure;
      return;
    }
    answer = asked.stdout as String;
  } else {
    answer = File(arguments.first).readAsStringSync();
  }
  final List<String> checks = [
    for (final String line in File(_required).readAsLinesSync())
      if (line.isNotEmpty) line,
  ];
  final List<String> problems = rulesetProblems(
    jsonDecode(answer) as List<Object?>,
    checks,
  );
  stdout.writeln([...problems, '${problems.length} problems'].join('\n'));
  exitCode = problems.isEmpty ? 0 : _failure;
}
