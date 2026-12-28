/// Changes the code in small ways and fails when the tests do not notice.
///
/// `dart run tool/mutate.dart [--changed=<base>] [--shard=<i>/<n>]`
/// `[--jobs=<n>]`. With `--changed` only the lines that differ from the base
/// are changed. A survivor passes only with a reason in tool/equivalents.json.
library;

import 'dart:io';

import 'mutation/coverage_map.dart';
import 'mutation/mutants.dart';
import 'mutation/record.dart';
import 'mutation/workspace.dart';

const int _failure = 1;
const int _defaultJobs = 2;
const int _count = 2;
const String _report = 'build/mutation';
final RegExp _position = RegExp(r':\d+ ');
final RegExp _hunk = RegExp(r'^@@ .* \+(\d+)(?:,(\d+))? @@');

Future<void> main(List<String> arguments) async {
  final Map<String, String> options = {
    for (final String argument in arguments)
      argument.split('=').first: argument.split('=').last,
  };
  final List<Mutant> mutants = await _chosen(options);
  stdout.writeln('${mutants.length} mutants');
  if (mutants.isEmpty) {
    return;
  }
  Directory(_report).createSync(recursive: true);
  final int jobs = int.parse(options['--jobs'] ?? '$_defaultJobs');
  final CoverageMap coverage = await _cover(jobs);
  final List<Mutant> survivors = await _run(mutants, coverage, jobs);
  final List<Mutant> open = unexplained(
    survivors,
    parseRecord(File(recordFile).readAsStringSync()),
  );
  File('$_report/survivors.txt').writeAsStringSync(open.join('\n'));
  stdout.writeln(
    [...open, '${open.length} mutants survived without a reason'].join('\n'),
  );
  exitCode = open.isEmpty ? 0 : _failure;
}

/// The mutants of lib, narrowed by the options.
Future<List<Mutant>> _chosen(Map<String, String> options) async {
  final List<String> files = [
    for (final FileSystemEntity entry in Directory(
      'lib',
    ).listSync(recursive: true))
      if (entry is File &&
          entry.path.endsWith('.dart') &&
          !entry.path.contains('app_localizations'))
        entry.path,
  ]..sort();
  final List<Mutant> mutants = [
    for (final file in files) ...mutantsOf(file, File(file).readAsStringSync()),
  ];
  final String? again = options['--recheck'];
  final String? only = options['--only'];
  if (only != null) {
    return mutantsOf(only, File(only).readAsStringSync());
  }
  if (again != null) {
    return _among(mutants, again);
  }
  final String? base = options['--changed'];
  return _shard(
    base == null ? mutants : await _narrowed(mutants, base),
    options['--shard'],
  );
}

/// The mutants that a list of survivors names, wherever their lines moved.
List<Mutant> _among(List<Mutant> mutants, String list) {
  final Set<String> wanted = {
    for (final String line in File(list).readAsLinesSync())
      line.replaceFirst(_position, ' '),
  };
  return [
    for (final Mutant m in mutants)
      if (wanted.contains('$m'.replaceFirst(_position, ' '))) m,
  ];
}

Future<List<Mutant>> _narrowed(List<Mutant> mutants, String base) async {
  final Set<String> changed = await _changedLines(base);
  return [
    for (final Mutant m in mutants)
      if (changed.contains('${m.place.file}:${m.place.line}')) m,
  ];
}

/// The part `i/n` of the list, or all of it.
List<Mutant> _shard(List<Mutant> mutants, String? shard) {
  if (shard == null) {
    return mutants;
  }
  final List<int> parts = shard.split('/').map(int.parse).toList();
  return [
    for (var i = parts.first; i < mutants.length; i += parts.last) mutants[i],
  ];
}

/// Every line of lib that differs from [base], as file and number.
Future<Set<String>> _changedLines(String base) async {
  final ProcessResult diff = await Process.run('git', [
    'diff',
    '-U0',
    base,
    '--',
    'lib',
  ]);
  if (diff.exitCode != 0) {
    throw ProcessException('git', ['diff', base], '${diff.stderr}');
  }
  final changed = <String>{};
  var file = '';
  for (final String line in (diff.stdout as String).split('\n')) {
    if (line.startsWith('+++ b/')) {
      file = line.substring('+++ b/'.length);
    }
    final RegExpMatch? match = _hunk.firstMatch(line);
    if (match != null) {
      final int first = int.parse(match[1]!);
      final int count = int.parse(match[_count] ?? '1');
      changed.addAll([
        for (var i = 0; i < count; i++) '$file:${first + i}',
      ]);
    }
  }
  return changed;
}

/// Runs each test file once to learn which lines it runs.
Future<CoverageMap> _cover(int jobs) async {
  final map = CoverageMap();
  final List<String> tests = testFiles('test');
  final Iterator<String> queue = tests.iterator;
  final reports = '${Directory.current.path}/$_report';
  Future<void> worker() async {
    final space = Workspace.copy();
    for (var i = 0; i < tests.length && queue.moveNext(); i++) {
      final String test = queue.current;
      final report = '$reports/${test.replaceAll('/', '_')}.info';
      map.add(test, await space.cover(test, report));
    }
    space.delete();
  }

  final List<void> _ = await Future.wait([
    for (var i = 0; i < jobs; i++) worker(),
  ]);
  return map;
}

/// Tries every mutant and returns those that no test noticed.
Future<List<Mutant>> _run(
  List<Mutant> mutants,
  CoverageMap coverage,
  int jobs,
) async {
  final survivors = <Mutant>[];
  final Iterator<Mutant> queue = mutants.iterator;
  Future<void> worker() async {
    final space = Workspace.copy();
    for (var i = 0; i < mutants.length && queue.moveNext(); i++) {
      final Mutant mutant = queue.current;
      final (int first, int last) = mutant.place.lines;
      final List<String> tests = coverage.testsFor(
        mutant.place.file,
        first,
        last,
      );
      final Outcome outcome = tests.isEmpty
          ? Outcome.survived
          : await space.trial(mutant, tests);
      stdout.writeln('${outcome.name} $mutant');
      if (outcome == Outcome.survived) {
        survivors.add(mutant);
      }
    }
    space.delete();
  }

  final List<void> _ = await Future.wait([
    for (var i = 0; i < jobs; i++) worker(),
  ]);
  return survivors;
}
