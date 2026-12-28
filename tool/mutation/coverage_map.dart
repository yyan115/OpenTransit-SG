/// Which test files run which lines of the code.
library;

import 'dart:io';

/// Lines that each test file runs, for each file of lib.
class CoverageMap {
  /// An empty map.
  new();

  final Map<String, Map<String, Set<int>>> _lines = {};

  /// Adds the lcov report of one test file.
  void add(String test, Iterable<String> report) {
    var file = '';
    for (final line in report) {
      if (line.startsWith('SF:')) {
        file = line.substring('SF:'.length);
      } else if (line.startsWith('DA:') && !line.endsWith(',0')) {
        final String number = line.substring('DA:'.length).split(',').first;
        final bool _ = _lines
            .putIfAbsent(file, () => {})
            .putIfAbsent(test, () => {})
            .add(int.parse(number));
      }
    }
  }

  /// Test files that run any line from [first] to [last] of [file].
  List<String> testsFor(String file, int first, int last) => [
    for (final MapEntry<String, Set<int>> test
        in (_lines[file] ?? const <String, Set<int>>{}).entries)
      if (test.value.any((line) => line >= first && line <= last)) test.key,
  ]..sort();
}

/// Every test file under [folder].
List<String> testFiles(String folder) => [
  for (final FileSystemEntity entry in Directory(
    folder,
  ).listSync(recursive: true))
    if (entry is File && entry.path.endsWith('_test.dart')) entry.path,
]..sort();
