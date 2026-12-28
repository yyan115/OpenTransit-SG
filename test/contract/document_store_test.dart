import 'dart:io';

import 'package:opentransit_sg/data/file_store.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

Future<void> _contract(DocumentStore store) async {
  expect(await store.read('x.json'), isNull);
  await store.write('x.json', 'one');
  await store.write('x.json', 'two');
  expect(await store.read('x.json'), 'two');
}

void main() {
  test('[EXTRA-3] MemoryStore keeps the last text', () async {
    await expectLater(_contract(MemoryStore()), completes);
  });

  test('[EXTRA-3] FileStore keeps the last text', () async {
    final Directory folder = Directory.systemTemp.createTempSync('contract');
    addTearDown(() => folder.deleteSync(recursive: true));
    await expectLater(_contract(FileStore(folder)), completes);
  });
}
