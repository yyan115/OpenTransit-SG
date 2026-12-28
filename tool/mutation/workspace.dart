/// A copy of the project in which mutants are tried, one at a time.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'mutants.dart';

/// What the tests did with a mutant.
enum Outcome {
  /// A test failed.
  killed,

  /// Every test passed.
  survived,

  /// The change does not compile.
  invalid,
}

const Duration _limit = Duration(minutes: 10);
const List<String> _quick = ['test/unit/', 'test/contract/'];
const List<String> _copied = [
  'pubspec.yaml',
  'pubspec.lock',
  'l10n.yaml',
  'analysis_options.yaml',
  '.dart_tool/package_config.json',
  '.dart_tool/package_graph.json',
];
const List<String> _linked = ['assets', 'test', 'tool', 'requirements.json'];

/// A folder with its own lib.
class Workspace {
  new _(this.root);

  /// Copies the project at the current folder.
  factory copy() {
    final String source = Directory.current.path;
    final String root = Directory.systemTemp.createTempSync('mutants').path;
    for (final String name in _copied) {
      if (File('$source/$name').existsSync()) {
        final Directory _ = Directory('$root/$name').parent
          ..createSync(recursive: true);
        final File _ = File('$source/$name').copySync('$root/$name');
      }
    }
    for (final String name in _linked) {
      Link('$root/$name').createSync('$source/$name');
    }
    for (final FileSystemEntity entry in Directory(
      '$source/lib',
    ).listSync(recursive: true)) {
      if (entry is File) {
        final String name = entry.path.substring(source.length + 1);
        final Directory _ = File('$root/$name').parent
          ..createSync(recursive: true);
        final File _ = entry.copySync('$root/$name');
      }
    }
    return Workspace._(root);
  }

  /// The folder of the copy.
  final String root;

  /// Runs [tests] on the code with [mutant], then puts the file back.
  Future<Outcome> trial(Mutant mutant, List<String> tests) async {
    final file = File('$root/${mutant.place.file}');
    final String original = file.readAsStringSync();
    file.writeAsStringSync(mutant.apply(original));
    Outcome outcome = Outcome.survived;
    for (final List<String> batch in _batches(tests)) {
      outcome = await _test(batch);
      if (outcome != Outcome.survived) {
        break;
      }
    }
    file.writeAsStringSync(original);
    assert(file.readAsStringSync() == original, 'put back');
    assert(tests.isNotEmpty, 'something ran');
    return outcome;
  }

  /// Runs one test file and returns its report of the lines it ran.
  Future<List<String>> cover(String test, String report) async {
    final ProcessResult result = await Process.run('flutter', [
      'test',
      '--no-pub',
      '--coverage',
      '--coverage-path=$report',
      test,
    ], workingDirectory: root);
    if (result.exitCode != 0) {
      throw ProcessException('flutter', ['test', test], '${result.stdout}');
    }
    return File(report).readAsLinesSync();
  }

  /// The quick tests first, because most mutants end there.
  static List<List<String>> _batches(List<String> tests) {
    bool quick(String test) => _quick.any(test.startsWith);
    return [
      for (final batch in [
        tests.where(quick).toList(),
        tests.where((t) => !quick(t)).toList(),
      ])
        if (batch.isNotEmpty) batch,
    ];
  }

  Future<Outcome> _test(List<String> tests) async {
    final Process process = await Process.start('flutter', [
      'test',
      '--no-pub',
      '--fail-fast',
      ...tests,
    ], workingDirectory: root);
    final Future<String> output = process.stdout.transform(utf8.decoder).join();
    final Future<String> errors = process.stderr.transform(utf8.decoder).join();
    var late = false;
    final timer = Timer(_limit, () => late = process.kill());
    final int code = await process.exitCode;
    timer.cancel();
    final text = '${await output}${await errors}';
    // A stopped run of Flutter ends like one that passed. Tests that never
    // end are noticed, so the mutant counts as found.
    if (late) {
      return Outcome.killed;
    }
    if (code == 0) {
      return Outcome.survived;
    }
    assert(code != 0, 'a failure');
    assert(text.isNotEmpty, 'a report');
    return text.contains('Compilation failed')
        ? Outcome.invalid
        : Outcome.killed;
  }

  /// Removes the copy.
  void delete() => Directory(root).deleteSync(recursive: true);
}
