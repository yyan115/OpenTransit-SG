/// Plants the faults of the checks that run a program on a copy.
library;

import 'dart:convert';
import 'dart:io';

import 'copy.dart';

const String _git = 'git';

Future<void> _commit(ProjectCopy copy, String message) async {
  for (final List<String> command in [
    [_git, 'add', '-A'],
    [
      _git,
      '-c',
      'user.name=t',
      '-c',
      'user.email=t@t',
      'commit',
      '-qm',
      message,
    ],
  ]) {
    final bool done = await copy.run(command);
    if (!done) {
      throw ProcessException(command.first, command.sublist(1));
    }
  }
}

/// A repository with one commit and the script of the change limits.
Future<ProjectCopy> _repository() async {
  final Directory folder = Directory.systemTemp.createTempSync('change');
  final copy = ProjectCopy.at(folder.path)
    ..copy('tool/ci/change_size.sh', 'change_size.sh');
  final bool _ = await copy.run([_git, 'init', '-qb', 'main']);
  await _commit(copy, 'base');
  final bool _ = await copy.run([_git, 'remote', 'add', 'origin', '.']);
  return copy;
}

/// Whether the limits of a change refuse [lines] lines, [body] and
/// [branches] branches.
Future<bool> _refused({
  int lines = 1,
  String body = 'why',
  int branches = 1,
}) async {
  final ProjectCopy copy = await _repository()
    ..write('change.txt', 'line\n' * lines);
  await _commit(copy, 'change');
  for (var i = 1; i < branches; i++) {
    final bool _ = await copy.run([_git, 'branch', 'work$i']);
  }
  final bool accepted = await copy.run([
    'bash',
    'change_size.sh',
    'HEAD~1',
    'HEAD',
    'A change',
    body,
  ]);
  copy.delete();
  return !accepted;
}

int _number(String path) => int.parse(File(path).readAsStringSync().trim());

/// Whether a repair whose test passes without it is refused.
Future<bool> _fixRefused(String fault) async {
  final copy = ProjectCopy.make()..copy('tool/ci/fix_test.sh', 'fix_test.sh');
  final bool _ = await copy.run([_git, 'init', '-qb', 'main']);
  await _commit(copy, 'base');
  copy.write(
    'test/unit/planted_fix_test.dart',
    '// ${File(fault).readAsStringSync()}'
        "import 'package:test/test.dart';\n"
        "void main() => test('x', () => expect(1, 1));\n",
  );
  await _commit(copy, 'fix');
  final bool accepted = await copy.run(['bash', 'fix_test.sh', 'HEAD~1']);
  copy.delete();
  return !accepted;
}

/// Whether a failed nightly run stops a change.
Future<bool> _nightlyStops(String fault) async {
  final Directory folder = Directory.systemTemp.createTempSync('nightly');
  final copy = ProjectCopy.at(folder.path)
    ..copy('tool/ci/nightly_gate.sh', 'nightly_gate.sh')
    ..write(
      'gh',
      '#!/bin/sh\necho ${File(fault).readAsStringSync().trim()}\n',
    );
  final bool _ = await copy.run(['chmod', '+x', 'gh']);
  final bool accepted = await copy.run(
    ['bash', 'nightly_gate.sh', 'A change'],
    environment: {'PATH': '${folder.path}:${Platform.environment['PATH']}'},
  );
  copy.delete();
  return !accepted;
}

/// Whether a mutant that no test notices fails the mutation run.
Future<bool> _mutantStops(String fault) async {
  final copy = ProjectCopy.make();
  Directory('${copy.root}/test').deleteSync(recursive: true);
  copy
    ..write('lib/planted_value.dart', File(fault).readAsStringSync())
    ..write(
      'test/planted_test.dart',
      "import 'package:opentransit_sg/planted_value.dart';\n"
          "import 'package:test/test.dart';\n"
          "void main() => test('x', () => expect(answer(), isNotNull));\n",
    );
  final bool accepted = await copy.run([
    'dart',
    'run',
    'tool/mutate.dart',
    '--only=lib/planted_value.dart',
  ]);
  copy.delete();
  return !accepted;
}

/// Whether the tests fail once the fault of a behaviour is in the code.
Future<bool> _behaviourBreaks(ProjectCopy copy, String fault) async {
  final patch =
      jsonDecode(File(fault).readAsStringSync()) as Map<String, Object?>;
  final file = patch['file']! as String;
  final find = patch['find']! as String;
  final String original = copy.read(file);
  if (!original.contains(find)) {
    return false;
  }
  copy.write(file, original.replaceFirst(find, patch['replace']! as String));
  final bool passed = await copy.run([
    'flutter',
    'test',
    '--no-pub',
    patch['test']! as String,
  ]);
  copy
    ..write(file, original)
    ..write('planted.txt', fault);
  return !passed;
}

/// The checks of programs that did not report their fault.
Future<List<String>> missedByPrograms(Set<(String, String)> planted) async {
  final copy = ProjectCopy.make();
  final missed = <String>[];
  for (final (String check, String fault) in planted) {
    final bool caught = switch (check) {
      'change-size' => await _refused(lines: _number(fault)),
      'change-description' => await _refused(body: ''),
      'branches' => await _refused(branches: _number(fault)),
      'fix-test' => await _fixRefused(fault),
      'nightly-gate' => await _nightlyStops(fault),
      'mutation' => await _mutantStops(fault),
      _ => !check.startsWith('break:') || await _behaviourBreaks(copy, fault),
    };
    if (!caught) {
      missed.add('$check did not report $fault');
    }
  }
  copy.delete();
  return missed;
}
