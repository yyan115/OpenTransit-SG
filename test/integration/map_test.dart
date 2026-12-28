import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:opentransit_sg/ui/map/map_layers.dart';
import 'package:opentransit_sg/ui/map/map_screen.dart';
import 'package:opentransit_sg/ui/stop_screen.dart';

import '../support/app_harness.dart';
import '../support/fake_map.dart';
import '../support/sample.dart';

const Duration _soon = Duration(minutes: 3);
const Duration _frame = Duration(milliseconds: 100);
const Duration _refresh = Duration(seconds: 21);
const int _frames = 4;
const int _bothBuses = 2;

Future<void> _frames100(WidgetTester tester) async {
  for (var i = 0; i < _frames; i++) {
    await tester.pump(_frame);
  }
}

Harness _harness() {
  var call = 0;
  final app = Harness(mapStyle: '/data/sg.pmtiles');
  app.arrivals.answer = (stop) {
    call++;
    return boardOf(stop, [
      arrivalIn(_soon, position: pointAt(call > 1 ? 1 : 0)),
      arrivalIn(
        _soon,
        service: '2',
        position: pointAt(1, north: 1),
        vehicle: const VehicleInfo(deck: DeckType.bendy),
      ),
    ]);
  };
  return app;
}

void main() {
  testWidgets('[MAP-1] stops are drawn and can be chosen', (tester) async {
    final map = FakeMap.install();
    final Harness app = _harness();
    await app.pumpScreen(tester, const MapScreen());
    map.loadStyle();
    await _frames100(tester);
    expect(map.features(stopsLayer), isNotEmpty);
    expect(find.text('Choose a bus on the map'), findsOneWidget);
    map
      ..tap(stopsLayer, 'unknown')
      ..tap(stopsLayer, stopD);
    await _frames100(tester);
    expect(find.text('Stop $stopD'), findsOneWidget);
    expect(map.features(busLayer), hasLength(_bothBuses));
    await unmount(tester);
  });

  testWidgets('[MAP-2] buses move along the road', (tester) async {
    final map = FakeMap.install();
    final Harness app = _harness();
    await app.pumpScreen(tester, const MapScreen());
    map.loadStyle();
    await _frames100(tester);
    map.tap(stopsLayer, stopD);
    await _frames100(tester);
    final Object? before = map.features(busLayer).first;
    await tester.pump(_refresh);
    app.now = monday.add(_soon);
    await _frames100(tester);
    expect(map.features(busLayer).first, isNot(equals(before)));
    await unmount(tester);
  });

  testWidgets('[MAP-3] the camera follows a chosen bus', (tester) async {
    final map = FakeMap.install();
    final Harness app = _harness();
    app.store.chosen = const AppSettings(theme: ThemeChoice.dark);
    await app.pumpScreen(tester, const MapScreen());
    map.loadStyle();
    await _frames100(tester);
    map.tap(stopsLayer, stopD);
    await _frames100(tester);
    await tester.tap(find.text('Bus 2'));
    await _frames100(tester);
    await tester.tap(find.text('Follow'));
    await _frames100(tester);
    expect(map.cameraMoves, greaterThan(0));
    await tester.tap(find.text('Stop following'));
    await tester.tap(find.text('Bus 2'));
    await _frames100(tester);
    map.tap(busLayer, '0');
    await _frames100(tester);
    expect(find.text('Stop following'), findsOneWidget);
    await tester.tap(find.text('Stop $stopD'));
    await tester.pump(_refresh);
    await tester.pumpAndSettle();
    expect(find.byType(StopScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[HOME-3] the map centres on the phone', (tester) async {
    final map = FakeMap.install();
    final Harness app = _harness();
    await app.pumpScreen(tester, const MapScreen());
    map.loadStyle();
    await _frames100(tester);
    await tester.tap(find.byTooltip('Centre on my location'));
    await _frames100(tester);
    expect(map.cameraMoves, 0);
    app.location.fixes = [pointAt(0)];
    await tester.tap(find.byTooltip('Centre on my location'));
    await _frames100(tester);
    expect(map.cameraMoves, greaterThan(0));
    expect(find.text('Stop $stopA'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[MAP-1] a hidden map stops asking', (tester) async {
    final map = FakeMap.install();
    final Harness app = _harness();
    Widget screen({required bool active}) => MapScreen(active: active);
    await app.pumpScreen(tester, screen(active: true));
    map.loadStyle();
    await _frames100(tester);
    map.tap(stopsLayer, stopA);
    await _frames100(tester);
    await app.pumpScreen(tester, screen(active: false));
    final int asked = app.arrivals.asked.length;
    await tester.pump(_refresh);
    expect(app.arrivals.asked.length, asked);
    await unmount(tester);
  });
}
