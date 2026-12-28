/// The source files the checks read, parsed and resolved.
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:path/path.dart' as path;

/// One source file with its place in the project.
class Source {
  new(this.name, this.text, [this.unit]);

  /// Path relative to the project root.
  final String name;
  final String text;

  /// Null for files that are not Dart.
  final ResolvedUnitResult? unit;

  List<String> get lines => text.split('\n');

  int lineOf(int offset) =>
      unit == null ? 0 : unit!.lineInfo.getLocation(offset).lineNumber;
}

class Project {
  new(this.root, this.sources);

  final String root;
  final List<Source> sources;

  Iterable<Source> dartUnder(List<String> folders) => sources.where(
    (s) => s.unit != null && folders.any((f) => s.name.startsWith(f)),
  );

  Iterable<Source> get dart => sources.where((s) => s.unit != null);
}

const List<String> codeFolders = ['lib', 'test', 'tool', 'integration_test'];
const String _kotlin = 'android/app/src/main/kotlin';
const String _generated = 'lib/l10n/app_localizations';
const String _faults = 'faults';

bool _isSource(String name) =>
    !name.startsWith(_generated) && !name.startsWith(_faults);

/// Reads every file under [folders] that the checks look at.
Future<Project> load(
  String root, {
  List<String> folders = const [...codeFolders, _kotlin],
}) async {
  final String base = path.normalize(path.absolute(root));
  final List<String> files = [
    for (final folder in folders)
      if (Directory(path.join(base, folder)).existsSync())
        for (final entry in Directory(
          path.join(base, folder),
        ).listSync(recursive: true))
          if (entry is File) entry.path,
  ]..sort();
  final collection = AnalysisContextCollection(includedPaths: [base]);
  final sources = <Source>[];
  for (final file in files) {
    final String name = path.relative(file, from: base);
    final Source? source = _isSource(name)
        ? await _read(collection, file, name)
        : null;
    if (source != null) {
      sources.add(source);
    }
  }
  assert(base.isNotEmpty, 'a root');
  assert(sources.every((s) => !s.name.startsWith(_faults)), 'no fixtures');
  return Project(base, sources);
}

Future<Source?> _read(
  AnalysisContextCollection collection,
  String file,
  String name,
) async {
  if (file.endsWith('.kt') || file.endsWith('.arb')) {
    return Source(name, File(file).readAsStringSync());
  }
  if (!file.endsWith('.dart')) {
    return null;
  }
  final SomeResolvedUnitResult result = await collection
      .contextFor(file)
      .currentSession
      .getResolvedUnit(file);
  return result is ResolvedUnitResult
      ? Source(name, result.content, result)
      : null;
}

/// A broken rule at a place.
class Finding {
  new(this.rule, this.file, this.line, this.message);

  final String rule;
  final String file;
  final int line;
  final String message;

  @override
  String toString() => '$file:$line [$rule] $message';
}

typedef Check = List<Finding> Function(Project project);
