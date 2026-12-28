/// The one command that runs every check, on a computer and on GitHub.
///
/// `dart run tool/check.dart` runs every stage that needs no phone. Name
/// stages to run only those, for example `dart run tool/check.dart code test`.
/// The stage `device` needs a phone or an emulator.
library;

import 'dart:io';

import 'checks/all.dart';
import 'checks/project.dart';
import 'stages.dart';

const int _failure = 1;

Future<void> main(List<String> arguments) async {
  if (!arguments.every(stages.containsKey)) {
    stderr.writeln('stages are ${stages.keys.join(' ')}');
    exitCode = _failure;
    return;
  }
  final List<String> failed = [
    for (final name in _chosen(arguments))
      if (!await _stage(name)) name,
  ];
  stdout.writeln(
    failed.isEmpty ? 'checks passed' : 'checks failed ${failed.join(' ')}',
  );
  exitCode = failed.isEmpty ? 0 : _failure;
}

/// The named stages, or every stage that needs no phone, in their order.
List<String> _chosen(List<String> arguments) => [
  for (final name in stages.keys)
    if (arguments.isEmpty
        ? !needsPhone.contains(name)
        : arguments.contains(name))
      name,
];

Future<bool> _stage(String name) async {
  assert(stages.containsKey(name), 'a known stage');
  stdout.writeln('== $name');
  if (name == 'code') {
    return await _checkCode();
  }
  for (final List<String> command in stages[name]!) {
    if (!await _run(command)) {
      return false;
    }
  }
  return true;
}

Future<bool> _checkCode() async {
  final Project project = await load('.');
  final List<Finding> findings = [
    for (final Check check in codeChecks.values) ...check(project),
  ];
  stdout.writeln(
    [...findings, '${findings.length} findings in the code'].join('\n'),
  );
  return findings.isEmpty;
}

Future<bool> _run(List<String> command) async {
  assert(command.isNotEmpty, 'a command');
  assert(command.first.isNotEmpty, 'a program');
  stdout.writeln('> ${command.join(' ')}');
  final Process process = await Process.start(
    command.first,
    command.sublist(1),
    mode: ProcessStartMode.inheritStdio,
  );
  return await process.exitCode == 0;
}
