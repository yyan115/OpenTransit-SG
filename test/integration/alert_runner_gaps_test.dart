import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/alert_runner.dart';
import 'package:opentransit_sg/composition.dart';
import 'package:opentransit_sg/domain/alert_request.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/l10n/app_localizations.dart';
import 'package:opentransit_sg/ui/services.dart';

import '../support/app_harness.dart';
import '../support/sample.dart';

const Duration _soon = Duration(minutes: 3);
const Duration _gone = Duration(minutes: -5);
const Duration _half = Duration(seconds: 30);
const int _services = 9;
const int _shown = 8;
const int _past = 4;
const String _paths = 'plugins.flutter.io/path_provider';

/// What the runner tells Android.
List<MethodCall> _listen(WidgetTester tester) {
  final List<MethodCall> calls = [];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    alertChannel,
    (call) async {
      calls.add(call);
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      alertChannel,
      null,
    ),
  );
  return calls;
}

Future<Map<String, Object?>> _widget(Harness app) async {
  await runAlert([const WidgetRequest(stopA).encode()], app.services);
  return jsonDecode(app.home.widget!) as Map<String, Object?>;
}

void main() {
  testWidgets('[EXTRA-1] the widget lists eight coming buses', (tester) async {
    final List<MethodCall> _ = _listen(tester);
    final app = Harness();
    app.arrivals.answer = (stop) => boardOf(stop, [
      arrivalIn(_gone, service: 'old'),
      for (var i = 0; i < _services; i++) arrivalIn(_soon, service: '$i'),
    ]);
    final List<String> lines = (await _widget(
      app,
    ))['lines']!.toString().split('\n');
    expect(lines, hasLength(_shown));
    expect(lines.first, '0  3 min');
  });

  testWidgets('[EXTRA-1] a widget without buses says so', (tester) async {
    final List<MethodCall> _ = _listen(tester);
    final app = Harness();
    app.arrivals.answer = (stop) => boardOf(stop, const []);
    expect((await _widget(app))['lines'], 'No estimate available');
    expect((await _widget(app))['title'], 'Stop $stopA');
  });

  testWidgets('[ALERT-1] a bus half a minute away is zero minutes away', (
    tester,
  ) async {
    final List<MethodCall> calls = _listen(tester);
    final app = Harness();
    app.arrivals.answer = (stop) =>
        boardOf(stop, [arrivalIn(_half)], at: monday);
    app.now = monday;
    await app.model.load();
    final runner = AlertRunner(
      app.services,
      lookupAppLocalizations(const Locale('en')),
      wait: (_) async {},
    );
    await runner.run(const ArrivalRequest(stopA, '1', 1));
    expect(
      (calls.single.arguments as Map<Object?, Object?>)['text'],
      '0 min to stop Stop $stopA',
    );
  });

  testWidgets('[TRIP-2] a ride past the end of the route is dropped', (
    tester,
  ) async {
    final List<MethodCall> calls = _listen(tester);
    final app = Harness();
    final runner = AlertRunner(
      app.services,
      lookupAppLocalizations(const Locale('en')),
      wait: (_) async {},
    );
    await runner.run(const RideRequest('1', 1, 0, _past));
    expect(calls, isEmpty);
    app.location.fixes = [pointAt(_past - 1)];
    await runner.run(const RideRequest('1', 1, 0, _past - 1));
    expect(
      (calls.last.arguments as Map<Object?, Object?>)['text'],
      'Stop $stopD',
    );
  });

  testWidgets('[DATA-3] a build of the app asks LTA and not the demo', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel(_paths),
      (call) async => '/nowhere',
    );
    await tester.runAsync(() async {
      final AppServices built = await buildServices(withMap: false);
      await expectLater(
        built.data.arrivals.arrivals(stopA),
        throwsA(isA<KeyMissing>()),
      );
      await expectLater(
        built.data.notices.notices(),
        throwsA(isA<KeyMissing>()),
      );
    });
  });
}
