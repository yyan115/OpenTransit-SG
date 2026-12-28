/// The steps that the device tests share.
library;

import 'package:flutter_test/flutter_test.dart';

const Duration _limit = Duration(seconds: 60);
const Duration _step = Duration(milliseconds: 200);

/// How far a list is moved while looking for something in it.
const double scrollStep = 200;

/// Pumps until [finder] finds something, without a fixed wait.
Future<void> until(WidgetTester tester, Finder finder) async {
  final int steps = _limit.inMilliseconds ~/ _step.inMilliseconds;
  for (var i = 0; i < steps; i++) {
    if (finder.evaluate().isNotEmpty) {
      return;
    }
    await tester.pump(_step);
  }
  expect(finder, findsWidgets);
}

/// Pumps until [done] holds.
Future<void> untilTrue(
  WidgetTester tester,
  Future<bool> Function() done,
) async {
  final int steps = _limit.inMilliseconds ~/ _step.inMilliseconds;
  for (var i = 0; i < steps; i++) {
    if (await done()) {
      return;
    }
    await tester.pump(_step);
  }
  expect(await done(), isTrue);
}

/// Waits for [finder], taps it and lets the next screen arrive. A screen with
/// a moving map never comes to rest, so it is not waited for.
Future<void> tap(
  WidgetTester tester,
  Finder finder, {
  bool settle = true,
}) async {
  await until(tester, finder);
  await tester.tap(finder.first);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(_step);
  }
}

/// Goes back one screen.
Future<void> back(WidgetTester tester) async {
  await tester.pageBack();
  await tester.pumpAndSettle();
}
