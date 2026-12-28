import 'dart:io';

import 'package:opentransit_sg/data/file_store.dart';
import 'package:test/test.dart';

const List<int> _notText = [0xff, 0xfe];

void main() {
  test('[EXTRA-3] documents are written whole and read back', () async {
    final Directory folder = await Directory.systemTemp.createTemp('store');
    addTearDown(() => folder.delete(recursive: true));
    final store = FileStore(Directory('${folder.path}/data'));
    expect(await store.read('a.json'), isNull);
    await store.write('a.json', '{}');
    expect(await store.read('a.json'), '{}');
    expect(File('${folder.path}/data/a.json.part').existsSync(), isFalse);
    File('${folder.path}/data/b.json').writeAsBytesSync(_notText);
    expect(await store.read('b.json'), isNull);
    expect(() => store.read('../x'), throwsA(isA<ArgumentError>()));
  });
}
