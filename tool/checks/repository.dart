/// Rules about the files of the repository that are not Dart.
library;

import 'dart:io';

import 'package:path/path.dart' as path;

import 'project.dart';

const Set<String> _binaries = {
  '.aar',
  '.apk',
  '.class',
  '.dex',
  '.dll',
  '.exe',
  '.jar',
  '.so',
};
const List<String> _headings = [
  'Install',
  'Features',
  'Privacy',
  'Security',
  'Build',
  'Contributing',
  'License',
];
const List<String> _required = [
  'LICENSE',
  'README.md',
  'pubspec.lock',
  '.github/dependabot.yml',
  '.github/required-checks.txt',
];
const List<String> _generated = ['build', '.dart_tool', '.git', 'coverage'];
final RegExp _pinned = RegExp(r'uses:\s+(\./\S+|\S+@[0-9a-f]{40})(\s|$)');
final RegExp _version = RegExp(r'^version: \d+\.\d+\.\d+\+\d+$');

/// The text of a file under the root, or nothing when it does not exist.
String _read(Project project, String name) {
  final file = File(path.join(project.root, name));
  return file.existsSync() ? file.readAsStringSync() : '';
}

/// Every file under the root that is not made by a tool.
List<String> _files(Project project, [String folder = '']) {
  final directory = Directory(path.join(project.root, folder));
  if (!directory.existsSync()) {
    return const [];
  }
  return [
    for (final FileSystemEntity entry in directory.listSync(
      recursive: true,
      followLinks: false,
    ))
      if (entry is File &&
          !path
              .split(path.relative(entry.path, from: project.root))
              .any(_generated.contains))
        path.relative(entry.path, from: project.root),
  ]..sort();
}

/// The workflows that a change waits for, and the minutes each job may take.
const List<String> _waitedFor = ['check.yml', 'codeql.yml'];
const int _minutes = 10;
const String _timeout = '    timeout-minutes: ';

bool _slow(String line) =>
    line.startsWith(_timeout) &&
    int.parse(line.substring(_timeout.length)) > _minutes;

/// Actions are pinned by their commit, permissions are stated, and no text of
/// an event reaches a shell.
List<Finding> checkWorkflows(Project project) {
  final findings = <Finding>[];
  for (final String name in _files(project, '.github')) {
    if (!name.endsWith('.yml') || name.endsWith('dependabot.yml')) {
      continue;
    }
    final List<String> lines = _read(project, name).split('\n');
    findings.addAll(_steps(name, lines));
    if (name.contains('workflows')) {
      findings.addAll(_workflow(name, lines));
    }
  }
  assert(findings.every((f) => f.rule == 'workflows'), 'one rule');
  assert(findings.every((f) => f.line > 0), 'a line');
  return findings;
}

/// The rules for a whole workflow.
Iterable<Finding> _workflow(String name, List<String> lines) sync* {
  if (!lines.contains('permissions:') &&
      !lines.contains('permissions: read-all')) {
    yield Finding('workflows', name, 1, 'state the permissions');
  }
  final int jobs = lines.where((l) => l.startsWith('    runs-on:')).length;
  final int limits = lines.where((l) => l.startsWith(_timeout)).length;
  if (limits < jobs) {
    yield Finding('workflows', name, 1, 'give each job a limit');
  }
  if (_waitedFor.any(name.endsWith) && lines.any(_slow)) {
    yield Finding('workflows', name, 1, 'a change waits too long');
  }
}

Iterable<Finding> _steps(String name, List<String> lines) sync* {
  final Set<int> scripts = _scripts(lines);
  for (var i = 0; i < lines.length; i++) {
    final String line = lines[i];
    if (scripts.contains(i) && line.contains(r'${{ github.event.')) {
      yield Finding('workflows', name, i + 1, 'pass it through env');
    }
    if (line.contains('uses:') && !_pinned.hasMatch(line)) {
      yield Finding('workflows', name, i + 1, 'pin the action by its commit');
    }
    if (line.trim().startsWith('pull_request_target')) {
      yield Finding('workflows', name, i + 1, 'runs code with secrets');
    }
  }
}

/// The numbers of the lines that are part of a shell command.
Set<int> _scripts(List<String> lines) {
  final found = <int>{};
  var script = -1;
  for (var i = 0; i < lines.length; i++) {
    final String line = lines[i];
    final int indent = line.length - line.trimLeft().length;
    if (line.trim().isNotEmpty && indent <= script) {
      script = -1;
    }
    if (line.trimLeft().replaceFirst('- ', '').startsWith('run:')) {
      script = indent;
    }
    if (script >= 0) {
      final bool _ = found.add(i);
    }
  }
  assert(found.every((i) => i < lines.length), 'lines of the file');
  return found;
}

/// No compiled program is stored in the repository.
List<Finding> checkBinaries(Project project) => [
  for (final String name in trackedFiles(project))
    if (_binaries.contains(path.extension(name)))
      Finding('binaries', name, 1, 'build it instead of storing it'),
];

/// The files of Git, or every file where there is no Git folder. The planted
/// faults are left out.
List<String> trackedFiles(Project project) {
  final List<String> all;
  if (Directory(path.join(project.root, '.git')).existsSync()) {
    final ProcessResult listed = Process.runSync('git', [
      'ls-files',
    ], workingDirectory: project.root);
    all = (listed.stdout as String).split('\n');
  } else {
    all = _files(project);
  }
  return [
    for (final String name in all)
      if (name.isNotEmpty && !name.startsWith('faults/')) name,
  ];
}

/// The files and sections that a reader and a tool expect.
List<Finding> checkRepository(Project project) {
  final String readme = _read(project, 'README.md');
  final String version = _read(project, 'pubspec.yaml');
  return [
    for (final String name in _required)
      if (!File(path.join(project.root, name)).existsSync())
        Finding('repository', name, 1, 'the file is missing'),
    for (final String heading in _headings)
      if (!readme.contains('\n## $heading\n'))
        Finding('repository', 'README.md', 1, 'add the section $heading'),
    if (!version.split('\n').any(_version.hasMatch))
      Finding('repository', 'pubspec.yaml', 1, 'write X.Y.Z+build'),
  ];
}

/// The settings of Android that protect the data on the phone.
List<Finding> checkManifest(Project project) {
  const manifest = 'android/app/src/main/AndroidManifest.xml';
  const network = 'android/app/src/main/res/xml/network_security.xml';
  final String text = _read(project, manifest);
  final Iterable<String> parts = RegExp(
    r'<(service|receiver|provider)\b[^>]*>',
  ).allMatches(text).map((m) => m[0]!);
  return [
    if (!text.contains('android:allowBackup="false"'))
      Finding('manifest', manifest, 1, 'keep the data out of backups'),
    if (parts.any((p) => !p.contains('android:exported="false"')))
      Finding('manifest', manifest, 1, 'do not export the component'),
    if (!_read(project, network).contains('cleartextTrafficPermitted="false"'))
      Finding('manifest', network, 1, 'refuse traffic without TLS'),
  ];
}
