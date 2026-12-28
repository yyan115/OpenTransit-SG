/// The writing rules of the project for text that people read. No em dash, no
/// semicolon and no colon.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;

import 'project.dart';

final RegExp _address = RegExp(r'[a-z]+://\S+');
final RegExp _code = RegExp('`[^`]*`');
final RegExp _banned = RegExp('\u{2014}|\u{2013}|;|:(?= |\$)', unicode: true);

/// The part of a line that a person reads.
String readable(String text) =>
    text.replaceAll(_address, '').replaceAll(_code, '');

bool breaksStyle(String text) => _banned.hasMatch(readable(text));

Finding _at(String file, int line) =>
    Finding('prose', file, line, 'no dash, semicolon or colon in text');

/// Comments of Dart and Kotlin.
List<Finding> checkComments(Project project) => [
  for (final Source source in project.sources)
    if (source.name.endsWith('.dart') || source.name.endsWith('.kt'))
      for (var i = 0; i < source.lines.length; i++)
        if (_isComment(source.lines[i]) && breaksStyle(_text(source.lines[i])))
          _at(source.name, i + 1),
];

bool _isComment(String line) {
  final String text = line.trimLeft();
  return (text.startsWith('//') && !text.startsWith('// ignore')) ||
      text.startsWith('/*') ||
      text.startsWith('* ');
}

String _text(String line) => line.trimLeft().replaceFirst(RegExp(r'^\S+'), '');

/// Interface text of the app and of Android.
List<Finding> checkTexts(Project project) {
  final findings = <Finding>[];
  final arb = File(path.join(project.root, 'lib/l10n/app_en.arb'));
  if (arb.existsSync()) {
    final Object? json = jsonDecode(arb.readAsStringSync());
    if (json is Map<String, Object?>) {
      for (final MapEntry<String, Object?> entry in json.entries) {
        final Object? value = entry.value;
        if (!entry.key.startsWith('@') &&
            value is String &&
            breaksStyle(value)) {
          findings.add(_at('lib/l10n/app_en.arb', 1));
        }
      }
    }
  }
  final android = File(
    path.join(project.root, 'android/app/src/main/res/values/strings.xml'),
  );
  if (android.existsSync()) {
    final Iterable<RegExpMatch> values = RegExp(
      '<string [^>]*>([^<]*)</string>',
    ).allMatches(android.readAsStringSync());
    if (values.any((m) => breaksStyle(m[1]!))) {
      findings.add(_at('strings.xml', 1));
    }
  }
  assert(findings.every((f) => f.rule == 'prose'), 'one rule');
  assert(project.root.isNotEmpty, 'a root');
  return findings;
}

/// Markdown outside code blocks, and the requirements and threats.
List<Finding> checkDocuments(Project project) {
  final findings = <Finding>[];
  for (final name in ['README.md', 'requirements.json', 'threats.json']) {
    final file = File(path.join(project.root, name));
    if (!file.existsSync()) {
      continue;
    }
    var fenced = false;
    final List<String> lines = file.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final String line = lines[i].trimLeft();
      if (line.startsWith('```')) {
        fenced = !fenced;
        continue;
      }
      final String text = name.endsWith('.json')
          ? line.replaceFirst(RegExp(r'^"[^"]*"\s*:'), '')
          : line;
      if (!fenced && breaksStyle(text)) {
        findings.add(_at(name, i + 1));
      }
    }
  }
  assert(findings.every((f) => f.rule == 'prose'), 'one rule');
  assert(findings.every((f) => f.line > 0), 'a line');
  return findings;
}

/// Markdown files beside README.md.
List<Finding> checkOneReadme(Project project) => [
  for (final FileSystemEntity entry in Directory(project.root).listSync())
    if (entry.path.endsWith('.md') && !entry.path.endsWith('/README.md'))
      Finding('one-readme', path.basename(entry.path), 1, 'use README.md'),
];
