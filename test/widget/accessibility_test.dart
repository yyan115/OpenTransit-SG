import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/settings.dart';

import '../support/app_harness.dart';
import '../support/screens.dart';

const Size _narrow = Size(320, 640);
const Size _wide = Size(800, 360);
const double _largeText = 2;

final LeakTesting _resizing = LeakTesting.settings.withIgnored(
  classes: ['TransformLayer'],
);

Future<void> _show(
  WidgetTester tester,
  Widget screen, {
  ThemeChoice theme = ThemeChoice.light,
}) async {
  final Harness app = filledHarness();
  app.store.chosen = AppSettings(theme: theme);
  await app.pumpScreen(tester, screen);
}

void main() {
  for (final MapEntry<String, Widget> screen in screens().entries) {
    testWidgets('[A11Y-1] ${screen.key} has large labelled targets', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await _show(tester, screen.value);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
      await unmount(tester);
    });

    // Flutter leaves the root layer behind when a test resizes the screen.
    testWidgets('[A11Y-2] ${screen.key} fits large text on small screens', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = _largeText;
      tester.view.devicePixelRatio = 1;
      for (final Size size in const [_narrow, _wide]) {
        tester.view.physicalSize = size;
        await _show(tester, screen.value);
        expect(tester.takeException(), isNull);
      }
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      await unmount(tester);
    }, experimentalLeakTesting: _resizing);
  }
}
