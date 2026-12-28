/// Reads a release APK and fails on Google services, on a permission that is
/// not listed and on a size above the limit.
///
/// `dart run tool/apk.dart <apk> <limits.json>`
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'dex.dart';
import 'gradle.dart';

/// Everything the app may ask the phone for.
const Set<String> allowedPermissions = {
  'android.permission.INTERNET',
  'android.permission.ACCESS_NETWORK_STATE',
  'android.permission.ACCESS_COARSE_LOCATION',
  'android.permission.ACCESS_FINE_LOCATION',
  'android.permission.POST_NOTIFICATIONS',
  'android.permission.FOREGROUND_SERVICE',
  'android.permission.FOREGROUND_SERVICE_DATA_SYNC',
  'android.permission.FOREGROUND_SERVICE_LOCATION',
  'io.github.yyan115.opentransitsg.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION',
};

/// Libraries of Google services, which the app never contains.
const List<String> bannedGroups = [
  'com.google.android.gms',
  'com.google.android.play',
  'com.google.android.datatransport',
  'com.google.firebase',
];

const int _failure = 1;
const int _arguments = 2;

final RegExp _permission = RegExp("uses-permission: name='([^']+)'");

/// Classes of a banned library that the APK defines.
List<String> bannedClasses(Iterable<String> classes) => [
  for (final String name in classes)
    if (bannedGroups.any(
      (g) => name.startsWith('L${g.replaceAll('.', '/')}/'),
    ))
      'the APK contains the class $name',
];

/// Libraries of the build that are banned.
List<String> bannedLibraries(Iterable<Library> libraries) => [
  for (final Library library in libraries)
    if (bannedGroups.any(library.group.startsWith))
      'the build uses ${library.name}',
];

/// Permissions in the output of `aapt2 dump permissions` that are not listed.
List<String> extraPermissions(String dump) => [
  for (final RegExpMatch match in _permission.allMatches(dump))
    if (!allowedPermissions.contains(match[1])) 'the APK asks for ${match[1]}',
];

/// A problem when the APK has more bytes than the limit.
List<String> tooLarge(int bytes, int limit) => [
  if (bytes > limit) 'the APK has $bytes bytes, the limit is $limit',
];

Future<void> main(List<String> arguments) async {
  if (arguments.length != _arguments) {
    stderr.writeln('usage apk.dart <apk> <limits.json>');
    exitCode = _failure;
    return;
  }
  final String apk = arguments.first;
  final limits = jsonDecode(
    File(arguments.last).readAsStringSync(),
  ) as Map<String, Object?>;
  final int bytes = File(apk).lengthSync();
  final List<String> problems = [
    ...bannedClasses(await _classes(apk)),
    ...bannedLibraries(await releaseLibraries()),
    ...extraPermissions(await _permissions(apk)),
    ...tooLarge(bytes, limits['apkBytes']! as int),
  ];
  stdout.writeln(
    [
      ...problems,
      '${problems.length} problems in $apk, $bytes bytes',
    ].join('\n'),
  );
  exitCode = problems.isEmpty ? 0 : _failure;
}

Future<List<String>> _classes(String apk) async {
  final ProcessResult names = await Process.run('unzip', ['-Z1', apk]);
  final List<String> files = [
    for (final String name in (names.stdout as String).split('\n'))
      if (name.startsWith('classes') && name.endsWith('.dex')) name,
  ];
  assert(files.isNotEmpty, 'an APK has code');
  final classes = <String>[];
  for (final file in files) {
    final ProcessResult dex = await Process.run('unzip', [
      '-p',
      apk,
      file,
    ], stdoutEncoding: null);
    classes.addAll(definedClasses(dex.stdout as Uint8List));
  }
  assert(classes.isNotEmpty, 'classes in the code');
  return classes;
}

Future<String> _permissions(String apk) async {
  final ProcessResult result = await Process.run(_aapt2(), [
    'dump',
    'permissions',
    apk,
  ]);
  if (result.exitCode != 0) {
    throw ProcessException('aapt2', ['dump'], '${result.stderr}');
  }
  return result.stdout as String;
}

/// The newest `aapt2` of the Android SDK.
String _aapt2() {
  final String sdk =
      Platform.environment['ANDROID_HOME'] ??
      File('android/local.properties')
          .readAsLinesSync()
          .firstWhere((l) => l.startsWith('sdk.dir='))
          .split('=')
          .last;
  final List<String> versions = [
    for (final FileSystemEntity entry in Directory(
      '$sdk/build-tools',
    ).listSync())
      entry.path,
  ]..sort();
  assert(versions.isNotEmpty, 'build tools are installed');
  return '${versions.last}/aapt2';
}
