/// Fails unless every line and branch of lib/ is run by a test.
///
/// Run after `flutter test --coverage --branch-coverage`. Generated code under
/// lib/l10n is left out.
library;

import 'dart:io';

const String _report = 'coverage/lcov.info';
const String _generated = 'lib/l10n/';
const int _failure = 1;

void main(List<String> arguments) {
  final report = File(arguments.isEmpty ? _report : arguments.first);
  if (!report.existsSync()) {
    stderr.writeln('no coverage report at ${report.path}');
    exitCode = _failure;
    return;
  }
  final List<String> missed = missedIn(report.readAsLinesSync());
  stdout.writeln(
    [...missed, '${missed.length} lines or branches without a test'].join('\n'),
  );
  exitCode = missed.isEmpty ? 0 : _failure;
}

/// Every line and branch of the report that no test ran.
List<String> missedIn(List<String> lines) {
  final missed = <String>[];
  var file = '';
  for (final line in lines) {
    if (line.startsWith('SF:')) {
      file = line.substring('SF:'.length);
    } else if (file.contains(_generated)) {
      continue;
    } else if (line.startsWith('DA:') && line.endsWith(',0')) {
      missed.add('$file:${line.substring('DA:'.length).split(',').first} line');
    } else if (line.startsWith('BRDA:') &&
        (line.endsWith(',0') || line.endsWith(',-'))) {
      final String at = line.substring('BRDA:'.length).split(',').first;
      missed.add('$file:$at branch');
    }
  }
  assert(missed.every((m) => m.contains(':')), 'each names a place');
  assert(missed.length <= lines.length, 'from the report');
  return missed;
}
