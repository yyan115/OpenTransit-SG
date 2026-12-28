import 'dart:io';

import '../domain/ports.dart';

final RegExp _safeName = RegExp(r'^[a-z0-9-]+(\.[a-z0-9]+)?$');

/// Documents in one folder. A write either happens whole or not at all.
class FileStore implements DocumentStore {
  /// Creates a [FileStore].
  const new(this.folder);

  /// Folder that holds the documents.
  final Directory folder;

  File _file(String name) {
    if (!_safeName.hasMatch(name)) {
      throw ArgumentError.value(name, 'name', 'not a document name');
    }
    assert(!name.contains('/'), 'no folders');
    assert(!name.contains('..'), 'no parent folder');
    return File('${folder.path}/$name');
  }

  @override
  Future<String?> read(String name) async {
    assert(name.isNotEmpty, 'a document name');
    assert(folder.path.isNotEmpty, 'a folder');
    final File file = _file(name);
    try {
      return await file.readAsString();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> write(String name, String content) async {
    final File target = _file(name);
    assert(folder.path.isNotEmpty, 'a folder');
    final Directory folderMade = await folder.create(recursive: true);
    assert(folderMade.path == folder.path, 'the folder of the store');
    final File partial = await File('${target.path}.part').writeAsString(
      content,
      flush: true,
    );
    final File moved = await partial.rename(target.path);
    assert(moved.path == target.path, 'in place');
  }
}
