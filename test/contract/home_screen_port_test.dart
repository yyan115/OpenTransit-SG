import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/platform/android_bridge.dart';

import '../support/fakes.dart';
import '../support/sample.dart';

void main() {
  testWidgets('[EXTRA-2] AndroidHomeScreen takes widget and shortcuts', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      platformChannel,
      (call) async => null,
    );
    for (final HomeScreenPort port in [
      const AndroidHomeScreen(),
      FakeHomeScreen(),
    ]) {
      await expectLater(port.showOnWidget('{}'), completes);
      await expectLater(port.setShortcuts({stopA: 'A'}), completes);
    }
  });
}
