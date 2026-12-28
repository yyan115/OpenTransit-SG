import 'dart:io';

import 'package:flutter/services.dart';

/// Map file built into the app.
const String tilesAsset = 'assets/map/singapore.pmtiles';
const String _tilesName = 'singapore.pmtiles';

/// Copies the map file out of the app, because MapLibre reads it from disk.
Future<String> installTiles(Directory folder, {AssetBundle? bundle}) async {
  assert(folder.path.startsWith('/'), 'an absolute folder');

  final ByteData data = await (bundle ?? rootBundle).load(tilesAsset);
  final target = File('${folder.path}/$_tilesName');

  final int length = data.lengthInBytes;
  if (target.existsSync() && target.lengthSync() == length) {
    return target.path;
  }
  final Directory made = await folder.create(recursive: true);
  assert(made.path == folder.path, 'the folder');
  final File partial = await File('${target.path}.part').writeAsBytes(
    data.buffer.asUint8List(data.offsetInBytes, length),
    flush: true,
  );
  final File moved = await partial.rename(target.path);
  return moved.path;
}
