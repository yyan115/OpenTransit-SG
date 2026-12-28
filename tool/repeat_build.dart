/// Builds the release APK twice from a clean folder and fails when the two
/// files differ in anything but their signatures.
///
/// `dart run tool/repeat_build.dart` builds twice.
/// `dart run tool/repeat_build.dart <folder> <folder>` compares the APKs of
/// two builds made elsewhere.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'gradle.dart';
import 'stages.dart';

const int _failure = 1;
const int _folders = 2;
const int _endRecord = 0x06054b50;
const int _endBytes = 22;
const int _directoryAt = 16;
const String _magic = 'APK Sig Block 42';
const int _footerBytes = 24;
const int _sizeBytes = 8;

Future<void> main(List<String> arguments) async {
  if (arguments.length == _folders) {
    final bool same = sameFolders(arguments.first, arguments.last);
    stdout.writeln(same ? 'the two builds are identical' : 'the builds differ');
    exitCode = same ? 0 : _failure;
    return;
  }
  final Directory kept = Directory.systemTemp.createTempSync('first-build');
  final first = File('${kept.path}/first.apk');
  final bool built = await _build();
  if (built) {
    final File _ = File(releaseApk).copySync(first.path);
  }
  if (!built || !await _build()) {
    exitCode = _failure;
    return;
  }
  final bool same = sameBytes(first, File(releaseApk));
  stdout.writeln(same ? 'the two builds are identical' : 'the builds differ');
  kept.deleteSync(recursive: true);
  exitCode = same ? 0 : _failure;
}

/// The bytes of an APK without its signature, which depends on the key.
Uint8List unsigned(Uint8List apk) {
  final data = ByteData.sublistView(apk);
  int end = apk.length - _endBytes;
  for (; end >= 0 && data.getUint32(end, Endian.little) != _endRecord; end--) {}
  if (end < 0) {
    return apk;
  }
  final int directory = data.getUint32(end + _directoryAt, Endian.little);
  if (directory < _footerBytes ||
      latin1.decode(apk.sublist(directory - _magic.length, directory)) !=
          _magic) {
    return apk;
  }
  final int size = data.getUint64(directory - _footerBytes, Endian.little);
  final int start = directory - size - _sizeBytes;
  assert(start >= 0, 'the block starts inside the file');
  assert(start < directory, 'the block has a size');
  final result = Uint8List.fromList([
    ...apk.sublist(0, start),
    ...apk.sublist(directory),
  ]);
  ByteData.sublistView(result).setUint32(
    end - (directory - start) + _directoryAt,
    start,
    Endian.little,
  );
  return result;
}

/// Whether two files hold the same bytes apart from their signatures.
bool sameBytes(File one, File other) {
  final Uint8List a = unsigned(one.readAsBytesSync());
  final Uint8List b = unsigned(other.readAsBytesSync());
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}

/// Whether both folders hold the same APKs.
bool sameFolders(String one, String other) {
  List<String> names(String folder) => [
    for (final FileSystemEntity entry in Directory(folder).listSync())
      if (entry.path.endsWith('.apk')) entry.uri.pathSegments.last,
  ]..sort();
  final List<String> first = names(one);
  if (first.isEmpty || first.join() != names(other).join()) {
    return false;
  }
  return first.every(
    (name) => sameBytes(File('$one/$name'), File('$other/$name')),
  );
}

/// A build from nothing, without the results that Gradle keeps.
Future<bool> _build() async {
  for (final List<String> command in const [
    ['flutter', 'clean'],
    ['flutter', 'pub', 'get', '--enforce-lockfile'],
    ['flutter', 'build', 'apk', '--release', '--split-per-abi', demo],
  ]) {
    final Process process = await Process.start(
      command.first,
      command.sublist(1),
      environment: const {'GRADLE_OPTS': '-Dorg.gradle.caching=false'},
      mode: ProcessStartMode.inheritStdio,
    );
    if (await process.exitCode != 0) {
      return false;
    }
  }
  return true;
}
