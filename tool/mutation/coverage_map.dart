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
  ///
  /// A constant and a field are read elsewhere and have no line that runs, so
  /// for those every test of the file is used, or every test there is.
  List<String> testsFor(String file, int first, int last) {
    final Map<String, Set<int>> ofFile =
        _lines[file] ?? const <String, Set<int>>{};
    final List<String> close = [
      for (final MapEntry<String, Set<int>> test in ofFile.entries)
        if (test.value.any((line) => line >= first && line <= last)) test.key,
    ];
    final List<String> chosen = close.isNotEmpty ? close : ofFile.keys.toList();
    assert(chosen.length >= close.length, 'no test is left out');
    assert(chosen.toSet().length == chosen.length, 'each test once');
    return (chosen.isNotEmpty ? chosen : _all())..sort();
  }

  List<String> _all() => {
    for (final Map<String, Set<int>> tests in _lines.values) ...tests.keys,
  }.toList();
}

/// Every test file under [folder].
List<String> testFiles(String folder) => [
  for (final FileSystemEntity entry in Directory(
    folder,
  ).listSync(recursive: true))
    if (entry is File && entry.path.endsWith('_test.dart')) entry.path,
]..sort();
