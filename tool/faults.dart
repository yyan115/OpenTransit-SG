/// Runs each check against its planted fault and fails when a check misses it.
///
/// `dart run tool/faults.dart`
library;

import 'dart:io';

import 'fault_runner/code.dart';
import 'fault_runner/inputs.dart';
import 'fault_runner/programs.dart';
import 'standards/model.dart';

const int _failure = 1;

/// Checks that are run on their fault elsewhere in this file.
const List<String> _elsewhere = ['code:', 'lint:'];

Future<void> main() async {
  final Set<(String, String)> planted = Standards.parse(
    File('standards.json').readAsStringSync(),
  ).planted;
  final Set<(String, String)> rest = {
    for (final (String check, String fault) in planted)
      if (!_elsewhere.any(check.startsWith) && check != 'format')
        if (caughtByInput(check, fault) == null) (check, fault),
  };
  final List<String> missed = [
    for (final (String check, String fault) in planted)
      if (caughtByInput(check, fault) == false) '$check did not report $fault',
    ...await _missedFormat(planted),
    ...await missedCode(planted),
    ...await missedLints(planted),
    ...await missedByPrograms(rest),
  ];
  stdout.writeln(
    [
      ...missed,
      '${planted.length} planted faults, ${missed.length} missed',
    ].join('\n'),
  );
  exitCode = missed.isEmpty ? 0 : _failure;
}

Future<List<String>> _missedFormat(Set<(String, String)> planted) async {
  final missed = <String>[];
  for (final (String check, String fault) in planted) {
    if (check != 'format') {
      continue;
    }
    final Directory folder = Directory.systemTemp.createTempSync('format');
    final File file = File(fault).copySync('${folder.path}/fault.dart');
    final ProcessResult result = await Process.run('dart', [
      'format',
      '--output=none',
      '--set-exit-if-changed',
      file.path,
    ]);
    folder.deleteSync(recursive: true);
    if (result.exitCode == 0) {
      missed.add('format did not report $fault');
    }
  }
  return missed;
}
