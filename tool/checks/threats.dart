/// Every threat has a mitigation that a test or a check holds in place.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;

import 'project.dart';
import 'tests.dart';

const String _threats = 'threats.json';

List<Finding> checkThreats(Project project) {
  final file = File(path.join(project.root, _threats));
  if (!file.existsSync()) {
    return [Finding('threats', _threats, 1, 'the threat model is missing')];
  }
  final Map<String, Object?> wanted = requirements(project.root);
  final entries = jsonDecode(file.readAsStringSync()) as List<Object?>;
  bool held(Object? check) =>
      check is String &&
      (wanted.containsKey(check) ||
          File(path.join(project.root, check)).existsSync());
  return [
    for (var i = 0; i < entries.length; i++)
      if (entries[i]
          case {
            'threat': final String threat,
            'mitigation': final String mitigation,
            'check': final Object? check,
          }
          when threat.isNotEmpty && mitigation.isNotEmpty && held(check))
        ...const <Finding>[]
      else
        Finding('threats', _threats, i + 1, 'an entry without a working check'),
  ];
}
