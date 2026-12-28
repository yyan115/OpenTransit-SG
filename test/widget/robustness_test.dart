import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/domain/settings.dart';

import '../support/app_harness.dart';
import '../support/screens.dart';

const int _seeds = 6;
const int _steps = 60;
const int _codes = 100;
const Duration _frame = Duration(milliseconds: 300);
const List<int> _leads = [minLeadMinutes, maxLeadMinutes];

/// Every setting with every other one, and with where the data comes from.
final List<(AppSettings, NetworkOrigin, bool)> _combinations = [
  for (final theme in ThemeChoice.values)
    for (final lead in _leads)
      for (final wheelchair in const [false, true])
        for (final origin in NetworkOrigin.values)
          for (final demo in const [false, true])
            (
              AppSettings(
                theme: theme,
                leadMinutes: lead,
                wheelchairOnly: wheelchair,
              ),
              origin,
              demo,
            ),
];

/// Taps something that can be tapped, or types, or goes back.
Future<void> _act(WidgetTester tester, Random random) async {
  final Finder targets = find
      .byWidgetPredicate(
        (w) => w is InkResponse || w is ButtonStyleButton || w is TextField,
      )
      .hitTestable();
  final int count = targets.evaluate().length;
  final int choice = random.nextInt(count + 1);
  if (choice == count) {
    final NavigatorState navigator = tester.state(find.byType(Navigator).first);
    final bool _ = await navigator.maybePop();
  } else if (tester.widget(targets.at(choice)) is TextField) {
    await tester.enterText(targets.at(choice), '${random.nextInt(_codes)}');
  } else {
    await tester.tap(targets.at(choice), warnIfMissed: false);
  }
  await tester.pump(_frame);
  await tester.pump(_frame);
}

void main() {
  testWidgets('[COMB-1] every combination of settings shows the app', (
    tester,
  ) async {
    for (final (settings, origin, demo) in _combinations) {
      final app = Harness(isDemo: demo);
      app.store.chosen = settings;
      app.network.origin = origin;
      await app.pumpApp(tester);
      expect(tester.takeException(), isNull, reason: '$origin $demo');
      expect(find.byType(NavigationBar), findsOneWidget);
      await unmount(tester);
    }
  });

  for (var seed = 0; seed < _seeds; seed++) {
    testWidgets('[ROBUST-1] random use does not fail, seed $seed', (
      tester,
    ) async {
      final random = Random(seed);
      final Harness app = filledHarness();
      await app.pumpApp(tester);
      for (var step = 0; step < _steps; step++) {
        await _act(tester, random);
        expect(tester.takeException(), isNull, reason: 'step $step');
      }
      await unmount(tester);
    });
  }
}
