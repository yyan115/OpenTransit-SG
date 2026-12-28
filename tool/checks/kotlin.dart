/// Limits of size and tangle for the Kotlin code.
library;

import 'project.dart';
import 'size.dart';

final RegExp _function = RegExp(r'\bfun\b[^(]*\(');
final RegExp _branch = RegExp(
  r'\bif\b|\bfor\b|\bwhile\b|\bcatch\b|&&|\|\||->|\?:',
);
final RegExp _string = RegExp(r'"(?:[^"\\]|\\.)*"');

/// Code without strings and comments, one entry for each line.
List<String> _bare(Source source) => [
  for (final String line in source.lines)
    line.replaceAll(_string, '""').split('//').first,
];

List<Finding> checkKotlin(Project project) {
  final findings = <Finding>[];
  for (final Source source in project.sources) {
    if (!source.name.endsWith('.kt')) {
      continue;
    }
    final List<String> lines = _bare(source);
    for (var i = 0; i < lines.length; i++) {
      if (_function.hasMatch(lines[i])) {
        findings.addAll(_measure(source.name, lines, i));
      }
    }
  }
  assert(findings.every((f) => f.file.endsWith('.kt')), 'Kotlin only');
  assert(findings.every((f) => f.line > 0), 'a line');
  return findings;
}

int _count(String text, String char) => char.allMatches(text).length;

/// The number of parameters of the list that opens on line [first].
int _parameters(List<String> lines, int first) {
  final buffer = StringBuffer();
  var depth = 0;
  for (var i = first; i < lines.length; i++) {
    for (final String char in lines[i].split('')) {
      if (char == '(') {
        depth++;
      } else if (char == ')') {
        depth--;
        if (depth == 0) {
          final String list = buffer.toString().trim();
          return list.isEmpty ? 0 : _topLevelCommas(list) + 1;
        }
      }
      if (depth > 0 && !(char == '(' && depth == 1)) {
        buffer.write(char);
      }
    }
  }
  return 0;
}

int _topLevelCommas(String list) {
  var depth = 0;
  var commas = 0;
  final String text = list.endsWith(',')
      ? list.substring(0, list.length - 1)
      : list;
  for (final String char in text.split('')) {
    if ('(<['.contains(char)) {
      depth++;
    } else if (')>]'.contains(char)) {
      depth--;
    } else if (char == ',' && depth == 0) {
      commas++;
    }
  }
  assert(commas >= 0, 'a count');
  assert(commas < text.length || text.isEmpty, 'fewer commas than characters');
  return commas;
}

/// Where a function ends and how much it branches and nests.
(int, int, int) _span(List<String> lines, int first) {
  var depth = 0;
  var deepest = 0;
  var branches = 1;
  var opened = false;
  var last = first;
  for (var i = first; i < lines.length; i++) {
    final String line = lines[i];
    branches += _branch.allMatches(line).length;
    depth += _count(line, '{') - _count(line, '}');
    deepest = depth > deepest ? depth : deepest;
    opened = opened || line.contains('{');
    last = i;
    if (_ended(line, depth, opened: opened)) {
      break;
    }
  }
  assert(last >= first, 'ends after it starts');
  assert(branches > 0, 'at least one way through');
  return (last - first + 1, branches, deepest - 1);
}

bool _ended(String line, int depth, {required bool opened}) =>
    opened ? depth <= 0 : line.trim().isEmpty;

Iterable<Finding> _measure(String file, List<String> lines, int first) sync* {
  final (int length, int branches, int nesting) = _span(lines, first);
  Finding found(String rule, String message) =>
      Finding(rule, file, first + 1, message);
  if (length > maxFunctionLines) {
    yield found('function-length', 'a function of $length lines');
  }
  if (branches > maxComplexity) {
    yield found('complexity', 'complexity $branches');
  }
  if (nesting > maxNesting) {
    yield found('nesting', 'nests $nesting deep');
  }
  final int parameters = _parameters(lines, first);
  if (parameters > maxParameters) {
    yield found('parameters', '$parameters parameters');
  }
}
