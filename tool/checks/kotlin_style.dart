/// The mechanical rules of the Kotlin coding conventions.
library;

import 'package:path/path.dart' as path;

import 'project.dart';

const int _longest = 100;
const int _name = 3;

final Map<RegExp, String> _rules = {
  RegExp(r';\s*$'): 'no semicolon at the end of a line',
  RegExp('\t'): 'indent with spaces',
  RegExp(r'^import .*\*$'): 'name each import',
  RegExp(r'\)\s*:\s*Unit\b'): 'leave out the Unit return type',
  RegExp(r'^\s*(\w+ )*(class|interface|object) [a-z]'):
      'name a class in upper camel case',
  RegExp(r'^\s*(\w+ )*fun (<[^>]*> )?[A-Z_]'):
      'name a function in lower camel case',
  RegExp(r'^\s*(\w+ )*const val [A-Z0-9_]*[a-z]'):
      'name a constant in upper case',
  RegExp(r'^(\s{4})*(\s{1,3})[^\s*]'): 'indent by four spaces',
};

/// Problems of one Kotlin file.
List<Finding> _file(Source source) {
  final List<String> lines = source.lines;
  final List<String> types = [
    for (final String line in lines)
      if (RegExp(
            r'^(\w+ )*(class|interface|object) (\w+)',
          ).firstMatch(line)
          case final RegExpMatch match)
        match[_name]!,
  ];
  final String file = path.basenameWithoutExtension(source.name);
  return [
    for (var i = 0; i < lines.length; i++) ...[
      if (lines[i].length > _longest)
        Finding('kotlin-style', source.name, i + 1, 'a line is too long'),
      for (final MapEntry<RegExp, String> rule in _rules.entries)
        if (rule.key.hasMatch(lines[i]))
          Finding('kotlin-style', source.name, i + 1, rule.value),
    ],
    if (types.length == 1 && types.single != file)
      Finding('kotlin-style', source.name, 1, 'name the file after its class'),
  ];
}

List<Finding> checkKotlinStyle(Project project) => [
  for (final Source source in project.sources)
    if (source.name.endsWith('.kt')) ..._file(source),
];
