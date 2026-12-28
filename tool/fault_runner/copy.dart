/// A copy of the project that faults are planted into.
library;

import 'dart:io';

const List<String> _skipped = [
  '.git',
  '.gradle',
  '.kotlin',
  'build',
  'coverage',
  'faults',
];
const List<String> _linked = ['assets'];
const List<String> _resolved = [
  '.dart_tool/package_config.json',
  '.dart_tool/package_graph.json',
];

/// A temporary folder with the files of the project.
class ProjectCopy {
  /// Copies the project of the current folder.
  factory make() {
    final String source = Directory.current.path;
    final String root = Directory.systemTemp.createTempSync('faults').path;
    _walk(source, root, '');
    for (final String name in _resolved) {
      if (File('$source/$name').existsSync()) {
        ProjectCopy._(root)
            .write(name, File('$source/$name').readAsStringSync());
      }
    }
    for (final String name in _linked) {
      Link('$root/$name').createSync('$source/$name');
    }
    return ProjectCopy._(root);
  }

  const new _(this.root);

  /// An empty folder that is used in the same way.
  const new at(this.root);

  /// The folder of the copy.
  final String root;

  static void _walk(String source, String root, String folder) {
    final pending = <String>[folder];
    for (var i = 0; i < pending.length; i++) {
      for (final FileSystemEntity entry in Directory(
        '$source/${pending[i]}',
      ).listSync(followLinks: false)) {
        final String name = entry.path.substring(source.length + 1);
        final String clean = name.startsWith('/') ? name.substring(1) : name;
        final String last = clean.split('/').last;
        if (_skipped.contains(clean) ||
            _skipped.contains(last) ||
            _linked.contains(clean) ||
            last == '.dart_tool') {
          continue;
        }
        if (entry is Directory) {
          pending.add(clean);
        } else if (entry is File) {
          ProjectCopy._(root).copy(entry.path, clean);
        }
      }
    }
  }

  /// Puts a file of the project or of the faults at [name].
  void copy(String from, String name) {
    File('$root/$name').parent.createSync(recursive: true);
    final File _ = File(from).copySync('$root/$name');
  }

  /// Writes [text] at [name].
  void write(String name, String text) {
    File('$root/$name').parent.createSync(recursive: true);
    File('$root/$name').writeAsStringSync(text);
  }

  /// The text of the file at [name].
  String read(String name) => File('$root/$name').readAsStringSync();

  /// Runs a program in the copy and says whether it succeeded.
  Future<bool> run(
    List<String> command, {
    Map<String, String>? environment,
  }) async {
    final ProcessResult result = await Process.run(
      command.first,
      command.sublist(1),
      workingDirectory: root,
      environment: environment,
    );
    return result.exitCode == 0;
  }

  /// The output of a program run in the copy.
  Future<String> output(List<String> command) async {
    final ProcessResult result = await Process.run(
      command.first,
      command.sublist(1),
      workingDirectory: root,
    );
    return '${result.stdout}\n${result.stderr}';
  }

  /// Removes the copy.
  void delete() => Directory(root).deleteSync(recursive: true);
}
