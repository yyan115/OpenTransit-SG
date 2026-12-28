/// Reads which classes a dex file defines.
library;

import 'dart:convert';
import 'dart:typed_data';

const int _stringIds = 0x3c;
const int _typeIds = 0x44;
const int _classCount = 0x60;
const int _classDefs = 0x64;
const int _classDefBytes = 32;
const int _idBytes = 4;
const int _lengthBits = 0x80;

/// The type names, such as `Lcom/example/Name;`, of the classes in [dex].
///
/// A name that the code only refers to is not listed.
List<String> definedClasses(Uint8List dex) {
  final data = ByteData.sublistView(dex);
  int word(int at) => data.getUint32(at, Endian.little);
  final names = <String>[];
  final int count = word(_classCount);
  final int definitions = word(_classDefs);
  for (var i = 0; i < count; i++) {
    final int type = word(definitions + i * _classDefBytes);
    final int string = word(word(_typeIds) + type * _idBytes);
    names.add(_text(dex, word(word(_stringIds) + string * _idBytes)));
  }
  assert(names.length == count, 'one name for each class');
  assert(names.every((n) => n.startsWith('L')), 'class types');
  return names;
}

/// A string of the file, which starts with its length in base 128.
String _text(Uint8List dex, int at) {
  var start = at;
  for (; dex[start] >= _lengthBits; start++) {}
  start++;
  final int end = dex.indexOf(0, start);
  assert(end >= start, 'the string ends');
  assert(start > at, 'after the length');
  return utf8.decode(dex.sublist(start, end), allowMalformed: true);
}
