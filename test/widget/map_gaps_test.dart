import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/geo_path.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:opentransit_sg/domain/tracking.dart';
import 'package:opentransit_sg/ui/map/map_geojson.dart';
import 'package:opentransit_sg/ui/map/map_layers.dart';
import 'package:opentransit_sg/ui/map/map_model.dart';
import 'package:opentransit_sg/ui/map/map_screen.dart';
import 'package:opentransit_sg/ui/map/map_style.dart';

import '../support/app_harness.dart';
import '../support/fake_map.dart';
import '../support/sample.dart';

const Duration _soon = Duration(minutes: 3);
const Duration _frame = Duration(milliseconds: 100);
const Duration _half = Duration(seconds: 10);
const Duration _long = Duration(seconds: 41);
const int _frames = 4;
const double _metres = 0.6;
const double _length = 12;
const double _bendy = 18;
const double _width = 3;
const double _east = 90;
const double _tall = 4;
const int _two = 2;
const double _midway = 0.5;
const double _west = 270;
const double _degree = 1;

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < _frames; i++) {
    await tester.pump(_frame);
  }
}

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

/// The corners of the one bus of a shape, and its height.
(List<GeoPoint>, double) _bus(DeckType deck) {
  final Arrival arrival = arrivalIn(_soon, vehicle: VehicleInfo(deck: deck));
  final Map<String, Object> shape = busShape([
    DrawnBus(
      TrackedBus(0, arrival, pointAt(0)),
      PathPosition(pointAt(0), _east),
    ),
  ]);
  final Object? feature = (shape['features']! as List<Object?>).single;
  final data = jsonDecode(jsonEncode(feature)) as Map<String, Object?>;
  final geometry = data['geometry']! as Map<String, Object?>;
  final Object? ring = (geometry['coordinates']! as List<Object?>).single;
  return (
    [
      for (final Object? pair in ring! as List<Object?>)
        GeoPoint(
          ((pair! as List<Object?>).last! as num).toDouble(),
          ((pair as List<Object?>).first! as num).toDouble(),
        ),
    ],
    ((data['properties']! as Map<String, Object?>)['height']! as num)
        .toDouble(),
  );
}

void main() {
  test('[MAP-2] a bus is drawn at its size and along its way', () {
    final (List<GeoPoint> ring, double single) = _bus(DeckType.single);
    // Back left, front left and front right in the order they are drawn.
    expect(distanceMetres(ring[0], ring[1]), closeTo(_width, _metres));
    expect(distanceMetres(ring[1], ring[_two]), closeTo(_length, _metres));
    expect(ring.first, ring.last);
    // Heading east, the first corner is on the left, which is north.
    expect(ring[0].latitude, greaterThan(ring[1].latitude));
    expect(
      distanceMetres(ring[_two], ring[_two + 1]),
      closeTo(_width, _metres),
    );
    final GeoPoint middle = interpolate(ring[0], ring[_two], _midway);
    expect(distanceMetres(middle, pointAt(0)), lessThan(_metres));
    expect(bearingDegrees(ring[1], ring[_two]), closeTo(_west, _degree));
    final (List<GeoPoint> long, double same) = _bus(DeckType.bendy);
    expect(distanceMetres(long[1], long[_two]), closeTo(_bendy, _metres));
    expect(same, single);
    expect(single, lessThan(_tall));
    expect(_bus(DeckType.double).$2, greaterThan(_tall));
  });

  test('[MAP-2] the model follows the stop that is chosen', () {
    DateTime now = monday;
    final model = MapModel(sampleNetwork(), clock: () => now)..select(stopD);
    var told = 0;
    model
      ..addListener(() => told++)
      ..onBoard(
        boardOf(stopD, [arrivalIn(_soon, position: pointAt(0))]),
      );
    model.follow(model.buses.single.id);
    expect(told, _two);
    model.onBoard(boardOf(stopD, [arrivalIn(_soon, position: pointAt(1))]));
    expect(model.followed, isNotNull);
    now = monday.add(_half);
    final GeoPoint moving = model.drawn(now).single.at.point;
    expect(distanceMetres(moving, pointAt(0)), greaterThan(_length));
    expect(distanceMetres(moving, pointAt(1)), greaterThan(_length));
    expect(model.pathOf('9'), isNull);
    expect(model.pathOf('2')!.points.first, pointAt(_two));
    expect(model.pathOf('1')!.points.first, pointAt(0));
    final before = told;
    model.select(stopA);
    expect(told, greaterThan(before));
    expect(model.drawn(now), isEmpty);
    expect(model.followed, isNull);
    model.dispose();
  });

  testWidgets('[MAP-1] only a stop of the network can be chosen', (
    tester,
  ) async {
    final FakeMap map = await _open(tester, _harness());
    map
      ..tap(stopsLayer, 'unknown')
      ..tap('elsewhere', stopD);
    await _wait(tester);
    expect(find.text('Choose a bus on the map'), findsOneWidget);
    map.tap(stopsLayer, stopD);
    await tester.pump();
    expect(find.text('Stop following'), findsNothing);
    await _wait(tester);
    await unmount(tester);
  });

  testWidgets('[MAP-3] a service is chosen, followed and left', (tester) async {
    final FakeMap map = await _open(tester, _harness());
    map.tap(stopsLayer, stopD);
    await _wait(tester);
    Future<void> press(String label) async {
      await tester.tap(find.text(label));
      await _wait(tester);
    }

    bool selected(String label) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
        .selected;
    await press('Bus 2');
    expect(selected('Bus 2'), isTrue);
    await press('Follow');
    expect(selected('Bus 2'), isTrue);
    expect(selected('Bus 1'), isFalse);
    await press('Stop following');
    expect(find.text('Follow'), findsOneWidget);
    await press('Bus 2');
    expect(selected('Bus 2'), isFalse);
    await unmount(tester);
  });

  testWidgets('[MAP-1] a hidden map rests until it is shown again', (
    tester,
  ) async {
    final Harness app = _harness();
    final map = FakeMap.install();
    final shown = ValueNotifier<bool>(true);
    addTearDown(shown.dispose);
    await app.pumpScreen(
      tester,
      ValueListenableBuilder<bool>(
        valueListenable: shown,
        builder: (context, active, _) => MapScreen(active: active),
      ),
    );
    map.loadStyle();
    await _wait(tester);
    map.tap(stopsLayer, stopD);
    await _wait(tester);
    shown.value = false;
    await tester.pump();
    final int asked = app.arrivals.asked.length;
    await tester.pump(_long);
    expect(app.arrivals.asked, hasLength(asked));
    await unmount(tester);
  });

  testWidgets('[MAP-3] a tap on the position leaves the bus followed', (
    tester,
  ) async {
    final FakeMap map = await _open(tester, _harness());
    map.tap(stopsLayer, stopD);
    await _wait(tester);
    await tester.tap(find.text('Follow'));
    await _wait(tester);
    map.tap('me', 'here');
    await _wait(tester);
    expect(find.text('Stop following'), findsOneWidget);
    expect(map.added, [stopsLayer, 'route', busLayer, 'me']);
    expect(map.features('route'), isNotEmpty);
    await unmount(tester);
  });

  testWidgets('[HOME-3] the position of the phone is drawn', (tester) async {
    final Harness app = _harness();
    app.location.fixes = [pointAt(0)];
    final FakeMap map = await _open(tester, app);
    expect(map.features('me'), isEmpty);
    await tester.tap(find.byTooltip('Centre on my location'));
    await _wait(tester);
    expect(map.features('me'), hasLength(1));
    expect(map.features('route'), isEmpty);
    await unmount(tester);
  });

  testWidgets('[MAP-1] each theme has its own colours', (tester) async {
    for (final (brightness, land, label) in [
      (Brightness.light, MapColours.light.land, MapColours.dark.land),
      (Brightness.dark, MapColours.dark.land, MapColours.light.land),
    ]) {
      final Harness app = _harness();
      app.store.chosen = const AppSettings();
      final map = FakeMap.install();
      await app.pumpScreen(
        tester,
        Theme(
          data: ThemeData(brightness: brightness),
          child: const MapScreen(),
        ),
      );
      final style = jsonDecode(
        map.created['styleString'] as String,
      ) as Map<String, Object?>;
      final background =
          (style['layers']! as List<Object?>).first! as Map<String, Object?>;
      expect(background['paint'], {'background-color': land});
      expect(jsonEncode(style), contains('"$label"'));
      await unmount(tester);
    }
  });
}
