import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/platform/android_bridge.dart';

import '../support/fakes.dart';

/// Behaves as the alert service of Android does.
Future<Object?> Function(MethodCall) _android() {
  String? active;
  return (call) async {
    if (call.method == 'startAlert') {
      active = call.arguments as String;
      return true;
    }
    if (call.method == 'stopAlert') {
      active = null;
    }
    return call.method == 'activeAlert' ? active : null;
  };
}

void main() {
  testWidgets('[ALERT-1] AndroidAlerts reports the running alert', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      platformChannel,
      _android(),
    );
    for (final AlertPort port in [const AndroidAlerts(), FakeAlerts()]) {
      expect(await port.active(), isNull);
      expect(await port.start('request'), isTrue);
      expect(await port.active(), 'request');
      await port.stop();
      expect(await port.active(), isNull);
    }
  });
}
