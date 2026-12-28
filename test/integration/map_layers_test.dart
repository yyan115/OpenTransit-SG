import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibreMapController;
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:opentransit_sg/ui/about_screen.dart';
import 'package:opentransit_sg/ui/map/map_layers.dart';
import 'package:opentransit_sg/ui/map/map_screen.dart';

import '../support/app_harness.dart';
import '../support/fake_map.dart';
import '../support/sample.dart';

const Duration _soon = Duration(minutes: 3);
const Duration _frame = Duration(milliseconds: 100);
const Duration _refresh = Duration(seconds: 21);
const int _frames = 4;
const int _circles = 2;
const int _lines = 1;
const int _extrusions = 1;
const int _maxZoom = 15;
const int _version = 8;
const int _both = 2;

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < _frames; i++) {
    await tester.pump(_frame);
  }
}

/// Buses of two services at stop D and none elsewhere.
Harness _harness() {
  final app = Harness(mapStyle: '/data/sg.pmtiles');
  app.arrivals.answer = (stop) => boardOf(stop, [
    if (stop == stopD) ...[
      arrivalIn(_soon, position: pointAt(1)),
      arrivalIn(_soon, service: '2', position: pointAt(1, north: 1)),
    ],
  ]);
  return app;
}

Future<FakeMap> _open(WidgetTester tester, Harness app) async {
  final map = FakeMap.install();
  await app.pumpScreen(tester, const MapScreen());
  map.loadStyle();
  await _wait(tester);
  return map;
}

int _count(FakeMap map, Symbol call) =>
    map.calls.where((c) => c == call).length;

Map<String, Object?> _style(FakeMap map) =>
    jsonDecode(map.created['styleString'] as String) as Map<String, Object?>;

bool _selected(WidgetTester tester, String label) =>
    tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label)).selected;

void main() {
  testWidgets('[MAP-1] every source and layer is added once', (tester) async {
    final FakeMap map = await _open(tester, _harness());
    expect(
      map.sources.keys,
      containsAll([stopsLayer, 'route', busLayer, 'me']),
    );
    expect(_count(map, #addCircleLayer), _circles);
    expect(_count(map, #addLineLayer), _lines);
    expect(_count(map, #addFillExtrusionLayer), _extrusions);
    final Map<String, Object?> style = _style(map);
    expect(style['version'], _version);
    expect(jsonEncode(style), contains('"maxzoom":$_maxZoom'));
    final Object? options = map.created['options'];
    expect(options, containsPair('trackCameraPosition', true));
    expect(options, containsPair('attributionEnabled', false));
    await unmount(tester);
  });

  testWidgets('[MAP-1] the dark theme draws a dark map', (tester) async {
    final Harness light = _harness();
    final String bright = jsonEncode(_style(await _open(tester, light)));
    await unmount(tester);
    final Harness dark = _harness();
    dark.store.chosen = const AppSettings(theme: ThemeChoice.dark);
    final map = FakeMap.install();
    await dark.model.load();
    await tester.pumpWidget(const SizedBox());
    await dark.pumpScreen(
      tester,
      Theme(data: ThemeData.dark(), child: const MapScreen()),
    );
    expect(jsonEncode(_style(map)), isNot(bright));
    await unmount(tester);
  });

  testWidgets('[MAP-2] choosing another stop drops the buses', (tester) async {
    final Harness app = _harness();
    final FakeMap map = await _open(tester, app);
    map.tap(stopsLayer, stopD);
    await _wait(tester);
    expect(map.features(busLayer), isNotEmpty);
    map.tap(stopsLayer, stopA);
    await _wait(tester);
    expect(map.features(busLayer), isEmpty);
    expect(find.text('Follow'), findsNothing);
    await unmount(tester);
  });

  testWidgets('[MAP-3] following picks the service of the bus', (tester) async {
    final Harness app = _harness();
    final FakeMap map = await _open(tester, app);
    map.tap(stopsLayer, stopD);
    await _wait(tester);
    expect(_selected(tester, 'Bus 1'), isFalse);
    map.tap(busLayer, '1');
    await _wait(tester);
    expect(_selected(tester, 'Bus 2'), isTrue);
    expect(_selected(tester, 'Bus 1'), isFalse);
    app.arrivals.answer = (stop) => boardOf(stop, [
      arrivalIn(_soon, position: pointAt(1)),
    ]);
    app.now = monday.add(_soon);
    await tester.pump(_refresh);
    await _wait(tester);
    expect(map.features(busLayer), hasLength(1));
    expect(find.text('Stop following'), findsNothing);
    await unmount(tester);
  });

  testWidgets('[HOME-3] the map faces north on the phone', (tester) async {
    final Harness app = _harness();
    app.location.fixes = [pointAt(0)];
    final FakeMap map = await _open(tester, app);
    await tester.tap(find.byTooltip('Centre on my location'));
    await _wait(tester);
    expect(jsonEncode(map.camera.first), contains('"bearing":0'));
    await unmount(tester);
  });

  testWidgets('[MAP-1] one tap zooms the map in or out', (tester) async {
    final FakeMap map = await _open(tester, _harness());
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.tap(find.byTooltip('Zoom out'));
    await _wait(tester);
    expect(map.camera, hasLength(_both));
    expect(jsonEncode(map.camera.first), contains('zoomIn'));
    expect(jsonEncode(map.camera.last), contains('zoomOut'));
    await unmount(tester);
  });

  testWidgets('[MAP-1] a map that was closed is left alone', (tester) async {
    final Harness app = _harness();
    app.location.fixes = [pointAt(0)];
    final FakeMap map = await _open(tester, app);
    for (final String code in mapClosed) {
      map.failure = code;
      await tester.tap(find.byTooltip('Zoom in'));
      await tester.tap(find.byTooltip('Centre on my location'));
      await _wait(tester);
      expect(tester.takeException(), isNull);
    }
    final layers = MapLayers(
      MapLibreMapController(
        maplibrePlatform: map,
        annotationOrder: const [],
        annotationConsumeTapEvents: const [],
      ),
    );
    await expectLater(layers.zoom(closer: true), completes);
    map.failure = 'broken';
    await expectLater(
      layers.zoom(closer: true),
      throwsA(isA<PlatformException>()),
    );
    map.failure = null;
    await unmount(tester);
  });

  testWidgets('[MAP-1] a covered map stops asking', (tester) async {
    final Harness app = _harness();
    final FakeMap map = await _open(tester, app);
    map.tap(stopsLayer, stopD);
    await _wait(tester);
    final NavigatorState navigator = tester.state(find.byType(Navigator));
    final Future<void> _ = navigator.push(AboutScreen.route());
    await tester.pumpAndSettle();
    final int asked = app.arrivals.asked.length;
    await tester.pump(_refresh);
    expect(app.arrivals.asked.length, asked);
    await unmount(tester);
  });
}
