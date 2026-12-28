/// Plants the faults of the checks of the code and of the lint rules.
library;

import 'dart:io';

import '../checks/all.dart';
import '../checks/project.dart';
import 'copy.dart';

const String _tree = 'faults/tree/';
const String _lints = 'lib/fault_lints';
const String _renamed = '// copy as ';
const String _appendTo = 'faults/append/';

/// Folders in which a finding has to name the planted file.
const List<String> _located = [
  'android/',
  '.github/',
  'integration_test/',
  'lib/',
  'test/',
  'tool/',
];

/// Puts every file of the tree and every change into the copy.
void _plantTree(ProjectCopy copy) {
  for (final FileSystemEntity entry in Directory(
    _tree,
  ).listSync(recursive: true)) {
    if (entry is File) {
      copy.copy(entry.path, entry.path.substring(_tree.length));
    }
  }
  final String added = File('${_appendTo}pubspec.yaml').readAsStringSync();
  const section = 'dev_dependencies:\n';
  final String pubspec = copy
      .read('pubspec.yaml')
      .replaceFirst(section, '$section$added');
  copy
    ..write('pubspec.yaml', pubspec)
    ..write(
      'threats.json',
      File('${_appendTo}threats.json').readAsStringSync(),
    );
  for (final String name in File('faults/delete.txt').readAsLinesSync()) {
    File('${copy.root}/$name').deleteSync();
  }
  for (final String name in File('faults/make.txt').readAsLinesSync()) {
    copy.write(name, 'planted');
  }
}

/// The checks of the code that did not report their fault.
Future<List<String>> missedCode(Set<(String, String)> planted) async {
  final copy = ProjectCopy.make();
  _plantTree(copy);
  final Project project = await load(copy.root);
  final List<Finding> findings = [
    for (final Check check in codeChecks.values) ...check(project),
  ];
  copy.delete();
  return [
    for (final (String check, String fault) in planted)
      if (check.startsWith('code:') &&
          !caught(findings, check.substring('code:'.length), fault))
        '$check did not report $fault',
  ];
}

/// Whether the rule reported the fault.
bool caught(List<Finding> findings, String rule, String fault) {
  final String target = fault.startsWith(_tree)
      ? fault.substring(_tree.length)
      : '';
  final bool located = _located.any(target.startsWith);
  // A finding about a whole folder names no file.
  return findings.any(
    (f) =>
        f.rule == rule &&
        (!located || f.file == target || !f.file.contains('.')),
  );
}

/// The lint rules that did not report their fault.
Future<List<String>> missedLints(Set<(String, String)> planted) async {
  final copy = ProjectCopy.make();
  final Map<String, String> names = {};
  for (final (String check, String fault) in planted) {
    if (check.startsWith('lint:')) {
      final String text = File(fault).readAsStringSync();
      final String name = text.startsWith(_renamed)
          ? text.split('\n').first.substring(_renamed.length)
          : fault.split('/').last;
      names[check.substring('lint:'.length)] = name;
      copy.write('$_lints/$name', text);
    }
  }
  final String report = await copy.output([
    'dart',
    'analyze',
    '--format=machine',
    _lints,
  ]);
  copy.delete();
  final List<List<String>> lines = [
    for (final String line in report.split('\n')) line.split('|'),
  ];
  return [
    for (final MapEntry<String, String> lint in names.entries)
      if (!lines.any(
        (l) =>
            l.length > _file &&
            l[_code].toLowerCase() == lint.key.toLowerCase() &&
            l[_file].endsWith('/${lint.value}'),
      ))
        'lint:${lint.key} did not report its fault',
  ];
}

const int _code = 2;
const int _file = 3;
