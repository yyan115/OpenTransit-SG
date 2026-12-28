import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/alert_runner.dart';
import 'package:opentransit_sg/composition.dart';
import 'package:opentransit_sg/domain/alert_request.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/transit.dart';
import 'package:opentransit_sg/l10n/app_localizations.dart';
import 'package:opentransit_sg/platform/android_bridge.dart';
import 'package:opentransit_sg/platform/map_files.dart';
import 'package:opentransit_sg/ui/services.dart';

import '../support/app_harness.dart';
import '../support/sample.dart';

typedef _Answer = Object? Function(MethodCall call);

const String _files = 'plugins.flutter.io/path_provider';
const Duration _soon = Duration(minutes: 2);
const Duration _old = Duration(minutes: -3);
const int _walk = 60;
const int _alight = 3;
const int _minutes = 2;

List<MethodCall> _listen(
  WidgetTester tester,
  MethodChannel channel, [
  _Answer? answer,
]) {
  final List<MethodCall> calls = [];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
    call,
  ) async {
    calls.add(call);
    return answer?.call(call);
  });
  return calls;
}

Iterable<String> _texts(List<MethodCall> calls, String method) => [
  for (final call in calls.where((c) => c.method == method))
    jsonEncode(call.arguments),
];

Future<void> _noWait(Duration duration) async {}

void main() {
  testWidgets('[HOME-3] the phone position comes from Android', (tester) async {
    Object? fix = <double>[baseLatitude, baseLongitude];
    final List<MethodCall> _ = _listen(tester, platformChannel, (call) => fix);
    const location = AndroidLocation();
    expect(await location.current(), pointAt(0));
    fix = <double>[maxLatitude * _minutes, baseLongitude];
    expect(await location.current(), isNull);
    fix = null;
    expect(await location.current(), isNull);
  });

  testWidgets('[EXTRA-1] the Android calls carry their data', (tester) async {
    final List<MethodCall> calls = _listen(
      tester,
      platformChannel,
      (call) => switch (call.method) {
        'startAlert' || 'saveFile' => true,
        'activeAlert' || 'openFile' || 'launchStop' => 'x',
        _ => null,
      },
    );
    expect(await const AndroidAlerts().start('r'), isTrue);
    await const AndroidAlerts().stop();
    expect(await const AndroidAlerts().active(), 'x');
    await const AndroidHomeScreen().showOnWidget('w');
    await const AndroidHomeScreen().setShortcuts({stopA: 'A'});
    expect(await const AndroidFiles().save('a.json', '{}'), isTrue);
    expect(await const AndroidFiles().open(), 'x');
    expect(await launchStop(), 'x');
    await const AndroidAlerts().remind(monday, 'title', 'text');
    expect(calls.map((c) => c.method), contains('remind'));
  });

  testWidgets('[EXTRA-1] silence from Android counts as no', (tester) async {
    final List<MethodCall> _ = _listen(tester, platformChannel);
    expect(await const AndroidAlerts().start('r'), isFalse);
    expect(await const AndroidFiles().save('a.json', ''), isFalse);
  });

  testWidgets('[MAP-1] the map file is copied once', (tester) async {
    final Directory folder = Directory.systemTemp.createTempSync('tiles');
    addTearDown(() => folder.deleteSync(recursive: true));
    final bundle = _Bundle();
    await tester.runAsync(() async {
      final String path = await installTiles(folder, bundle: bundle);
      expect(File(path).readAsStringSync(), 'tiles');
      final DateTime first = File(path).lastModifiedSync();
      await installTiles(folder, bundle: bundle);
      expect(File(path).lastModifiedSync(), first);
    });
  });

  testWidgets('[DATA-3] the app is put together', (tester) async {
    final Directory folder = Directory.systemTemp.createTempSync('app');
    addTearDown(() => folder.deleteSync(recursive: true));
    final List<MethodCall> _ = _listen(
      tester,
      const MethodChannel(_files),
      (call) => folder.path,
    );
    await tester.runAsync(() async {
      final AppServices services = await buildServices(withMap: false);
      expect(services.info.isDemo, isFalse);
      final TransitNetwork network = await services.data.network.network();
      expect(network.stops, isNotEmpty);
      services.info.report(const NoConnection());
      await pumpEventQueue();
      expect(await services.info.readLog(), isNotNull);
      final AppServices mapped = await buildServices();
      expect(mapped.info.mapStyle, isNotNull);
    });
  });

  testWidgets('[ALERT-1] a running alert notifies and ends', (tester) async {
    final List<MethodCall> calls = _listen(tester, alertChannel);
    final app = Harness();
    var asked = 0;
    app.arrivals.answer = (stop) => boardOf(stop, [
      arrivalIn(asked++ == 0 ? _soon * _minutes : _soon),
      arrivalIn(_old),
    ]);
    final runner = AlertRunner(
      app.services,
      lookupAppLocalizations(const Locale('en')),
      wait: _noWait,
    );
    await runner.run(const ArrivalRequest(stopA, '1', _minutes));
    expect(_texts(calls, 'status'), isNotEmpty);
    expect(_texts(calls, 'notify').single, contains('Bus 1 is near'));
    calls.clear();
    await runner.run(const LeaveRequest(stopB, '1', _walk));
    expect(_texts(calls, 'notify'), isNotEmpty);
    calls.clear();
    await runner.run(const WidgetRequest(stopA));
    expect(app.home.widget, contains('Stop $stopA'));
    app.arrivals.answer = (stop) => boardOf(stop, []);
    await runner.run(const WidgetRequest('unknown'));
    expect(app.home.widget, contains('No estimate available'));
    calls.clear();
    await runner.run(const ArrivalRequest('unknown', '9', 1));
    expect(_texts(calls, 'notify').single, contains('did not come'));
  });

  testWidgets('[TRIP-2] a ride alert follows the ride', (tester) async {
    final List<MethodCall> calls = _listen(tester, alertChannel);
    final app = Harness();
    app.location.fixes = <GeoPoint>[
      pointAt(1),
      pointAt(_minutes),
      pointAt(_alight),
    ];
    final runner = AlertRunner(
      app.services,
      lookupAppLocalizations(const Locale('en')),
      wait: _noWait,
    );
    await runner.run(const RideRequest('1', 1, 0, _alight));
    expect(_texts(calls, 'status').first, contains('$_minutes stops left'));
    expect(_texts(calls, 'notify'), hasLength(_minutes));
    calls.clear();
    await runner.run(const RideRequest('9', 1, 0, _alight));
    await runner.run(const RideRequest('1', 1, 0, _alight * _alight));
    app.location.fixes = [];
    await runner.run(const RideRequest('1', 1, 0, _alight));
    expect(_texts(calls, 'notify'), isEmpty);
  });

  testWidgets('[ALERT-1] the alert entry point reports its end', (
    tester,
  ) async {
    final List<MethodCall> calls = _listen(tester, alertChannel);
    await runAlert([]);
    await runAlert(['junk']);
    final app = Harness();
    await runAlert([const WidgetRequest(stopA).encode()], app.services);
    expect(calls.where((c) => c.method == 'done'), hasLength(_alight));
  });
}

class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(utf8.encode('tiles'));
}
