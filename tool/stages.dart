/// The stages of the check command, in the order they run.
library;

import 'gradle.dart';

/// The size limit that only ever goes down.
const String apkLimits = 'tool/limits.json';

const List<String> _folders = ['lib', 'test', 'tool', 'integration_test'];

/// A demo build makes up arrival times.
const String demo = '--dart-define=DEMO=true';

/// The programs each stage runs. The stage `code` runs inside this process.
const Map<String, List<List<String>>> stages = {
  'code': [],
  'format': [
    ['dart', 'format', '--output=none', '--set-exit-if-changed', ..._folders],
  ],
  'analyze': [
    ['flutter', 'analyze', '--fatal-infos', '--fatal-warnings'],
  ],
  'test': [
    [
      'flutter',
      'test',
      '--coverage',
      '--branch-coverage',
      '--test-randomize-ordering-seed=random',
    ],
    ['dart', 'run', 'tool/coverage.dart'],
  ],
  'faults': [
    ['dart', 'run', 'tool/faults.dart'],
  ],
  'standards': [
    ['dart', 'run', 'tool/standards.dart'],
  ],
  'build': [
    ['flutter', 'build', 'apk', '--release', '--split-per-abi', demo],
    ['dart', 'run', 'tool/apk.dart', releaseApk, apkLimits],
  ],
  'repeat': [
    ['dart', 'run', 'tool/repeat_build.dart'],
  ],
  'vulnerabilities': [
    ['dart', 'run', 'tool/vulnerabilities.dart'],
  ],
  'ruleset': [
    ['dart', 'run', 'tool/ruleset.dart'],
  ],
  'mutation': [
    ['dart', 'run', 'tool/mutate.dart', '--changed=origin/main'],
  ],
  _device: [
    ['flutter', 'test', 'integration_test', demo],
  ],
};

const String _device = 'device';

/// Stages that run only when named, because they need a phone.
const Set<String> needsPhone = {_device};
