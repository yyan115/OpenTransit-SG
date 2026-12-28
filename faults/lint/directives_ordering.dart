import 'package:meta/meta.dart';

import 'dart:io';

@immutable
class Box {
  const Box(this.file);
  final File file;
}
