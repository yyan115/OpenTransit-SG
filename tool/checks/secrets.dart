/// Keys and tokens never enter the repository.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;

import 'project.dart';
import 'repository.dart';

final List<RegExp> _patterns = [
  RegExp('-----BEGIN [A-Z ]*PRIVATE KEY-----'),
  RegExp('gh[pousr]_[A-Za-z0-9]{36}'),
  RegExp('github_pat_[A-Za-z0-9_]{40}'),
  RegExp('AKIA[0-9A-Z]{16}'),
  RegExp('(AccountKey|LTA_KEY)["\']?\\s*[:=]\\s*["\']?[A-Za-z0-9+/]{22}=='),
];

List<Finding> checkSecrets(Project project) {
  final findings = <Finding>[];
  for (final String name in trackedFiles(project)) {
    final file = File(path.join(project.root, name));
    if (!file.existsSync()) {
      continue;
    }
    final List<String> lines = utf8
        .decode(file.readAsBytesSync(), allowMalformed: true)
        .split('\n');
    findings.addAll([
      for (var i = 0; i < lines.length; i++)
        if (_patterns.any((p) => p.hasMatch(lines[i])))
          Finding('secrets', name, i + 1, 'a key or a token'),
    ]);
  }
  assert(findings.every((f) => f.rule == 'secrets'), 'one rule');
  assert(findings.every((f) => f.line > 0), 'a line');
  return findings;
}
