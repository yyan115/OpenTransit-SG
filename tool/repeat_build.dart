/// Builds the release APK twice from a clean folder and fails when the two
/// files differ.
library;

import 'dart:io';

import 'gradle.dart';
import 'stages.dart';

const int _failure = 1;

Future<void> main() async {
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

/// Whether two files hold the same bytes.
bool sameBytes(File one, File other) {
  final List<int> a = one.readAsBytesSync();
  final List<int> b = other.readAsBytesSync();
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
