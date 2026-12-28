import 'package:test/test.dart';

void main() {
  test('[DATA-1] waits for a set time', () async {
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(true, isTrue);
  });
}
