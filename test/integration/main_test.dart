import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:opentransit_sg/alert_runner.dart';
import 'package:opentransit_sg/main.dart' as app;
import 'package:opentransit_sg/platform/android_bridge.dart';
import 'package:opentransit_sg/ui/app.dart';

import '../support/fake_map.dart';

const String _files = 'plugins.flutter.io/path_provider';
const int _turns = 500;

void main() {
  testWidgets(
    '[DATA-3] the app starts and shows its home',
    (tester) async {
      final _ = FakeMap.install();
      final Directory folder = Directory.systemTemp.createTempSync('main');
      addTearDown(() => folder.deleteSync(recursive: true));
      final List<String> ended = [];
      tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(
          const MethodChannel(_files),
          (call) async => folder.path,
        )
        ..setMockMethodCallHandler(platformChannel, (call) async => null)
        ..setMockMethodCallHandler(alertChannel, (call) async {
          ended.add(call.method);
          return null;
        });
      await tester.runAsync(() async {
        await app.main();
        await pumpEventQueue();
        await app.alertMain(const []);
      });
      await tester.pump();
      expect(find.byType(TransitApp), findsOneWidget);
      expect(ended, ['done']);
      // The network of the app is loaded and the home screen leaves its wait.
      for (var i = 0; i < _turns; i++) {
        if (find.text('No favourite stops yet').evaluate().isNotEmpty) {
          break;
        }
        await tester.runAsync(pumpEventQueue);
        await tester.pump();
      }
      expect(find.text('No favourite stops yet'), findsOneWidget);
      // Without a key the notices fail, and the log of that is written before
      // the folder goes away.
      final log = File('${folder.path}/data/log.txt');
      for (var i = 0; i < _turns && !log.existsSync(); i++) {
        await tester.runAsync(pumpEventQueue);
      }
      expect(log.existsSync(), isTrue);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      // The app keeps its model as long as the process runs.
    },
    experimentalLeakTesting: LeakTesting.settings.withIgnored(
      classes: ['AppModel'],
    ),
  );
}
