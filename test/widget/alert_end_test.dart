import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/alert_runner.dart';
import 'package:opentransit_sg/domain/alert_request.dart';
import 'package:opentransit_sg/domain/failure.dart';

import '../support/app_harness.dart';
import '../support/sample.dart';

void main() {
  testWidgets('[ALERT-1] an alert that fails still ends', (tester) async {
    final List<String> calls = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      alertChannel,
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    final app = Harness();
    app.arrivals.failure = const NoConnection();
    await app.model.load();
    await expectLater(
      runAlert([const WidgetRequest(stopA).encode()], app.services),
      throwsA(isA<NoConnection>()),
    );
    expect(calls, ['done']);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      alertChannel,
      null,
    );
  });
}
