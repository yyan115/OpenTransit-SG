import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/platform/android_bridge.dart';

import '../support/fakes.dart';

void main() {
  testWidgets('[HOME-3] AndroidLocation gives null without a fix', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      platformChannel,
      (call) async => null,
    );
    for (final LocationPort port in [const AndroidLocation(), FakeLocation()]) {
      expect(await port.current(), isNull);
    }
  });
}
