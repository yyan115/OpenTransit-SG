import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/platform/android_bridge.dart';

import '../support/fakes.dart';

void main() {
  testWidgets('[EXTRA-3] AndroidFiles saves and opens', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      platformChannel,
      (call) async => call.method == 'saveFile' ? true : null,
    );
    for (final FilePort port in [const AndroidFiles(), FakeFiles()]) {
      expect(await port.save('a.json', '{}'), isTrue);
      expect(await port.open(), isNull);
    }
  });
}
