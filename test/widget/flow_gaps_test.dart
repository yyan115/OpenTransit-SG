import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/data/bundled_network.dart';
import 'package:opentransit_sg/data/network_repository.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/journey.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/domain/transit.dart';
import 'package:opentransit_sg/platform/android_bridge.dart';
import 'package:opentransit_sg/ui/home_screen.dart';
import 'package:opentransit_sg/ui/journey_screen.dart';
import 'package:opentransit_sg/ui/service_screen.dart';
import 'package:opentransit_sg/ui/settings_screen.dart';
import 'package:opentransit_sg/ui/stop_screen.dart';
import 'package:opentransit_sg/ui/trips_screen.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';
import '../support/lta_samples.dart';
import '../support/sample.dart';

const Duration _soon = Duration(minutes: 3);
const int _stops = 9;
const int _listed = 8;
const int _services = 7;
const int _previewed = 6;
const double _edgeLatitude = 90;
const double _edgeLongitude = 180;
const double _beyond = 91;
const Size _tall = Size(800, 2000);
const List<int> _leads = [1, 2, 3, 5, 8, 10, 15, 20, 30];

// Flutter leaves the root layer behind when a test resizes the screen.
final LeakTesting _resized = LeakTesting.settings.withIgnored(
  classes: ['TransformLayer'],
);

/// A town with [stops] stops in a row, served by [services] services.
TransitNetwork _town({int stops = _stops, int services = 1}) {
  final List<BusStop> all = [
    for (var i = 0; i < stops; i++)
      BusStop('s$i', 'Gate $i', 'Long Road', pointAt(0, north: i)),
  ];
  return TransitNetwork(all, [
    for (var i = 0; i < services; i++)
      patternOf('$i', [for (final s in all) s.code]),
  ]);
}

void main() {
  testWidgets('[HOME-3] the eight nearest stops are listed', (tester) async {
    final app = Harness()..network.value = _town();
    app.location.fixes = [pointAt(0)];
    tester.view.physicalSize = _tall;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await app.pumpScreen(tester, const Scaffold(body: HomeScreen()));
    await tester.tap(find.text('Find stops near me'));
    await tester.pumpAndSettle();
    expect(find.textContaining('m walk'), findsNWidgets(_listed));
    expect(
      tester.getSemantics(find.text('Favourites')).flagsCollection.isHeader,
      isTrue,
    );
    await unmount(tester);
  }, experimentalLeakTesting: _resized);

  testWidgets('[HOME-1] a card previews six services', (tester) async {
    final app = Harness()..network.value = _town(services: _services);
    app.arrivals.answer = (stop) => boardOf(stop, [
      for (var i = 0; i < _services; i++) arrivalIn(_soon, service: '$i'),
    ]);
    await app.model.load();
    await app.model.putFavourite(const Favourite('s0'));
    await app.pumpScreen(tester, const Scaffold(body: HomeScreen()));
    final String preview = tester
        .widgetList<Text>(find.textContaining('3 min'))
        .single
        .data!;
    expect('3 min'.allMatches(preview), hasLength(_previewed));
    expect(find.text('No favourite stops yet'), findsNothing);
    await unmount(tester);
  });

  testWidgets('[STOP-3] a stop shows its name and road', (tester) async {
    final app = Harness()..network.value = _town();
    await app.pumpScreen(tester, const StopScreen('s1'));
    expect(find.text('Gate 1'), findsWidgets);
    expect(find.text('Long Road'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[ALERT-3] a last bus reminder is confirmed', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, const StopScreen(stopA));
    await tester.tap(find.byTooltip('Alert when near').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remind before the last bus'));
    await tester.pumpAndSettle();
    expect(find.text('Alert set'), findsOneWidget);
    expect(find.text('The alert could not start'), findsNothing);
    await unmount(tester);
  });

  testWidgets('[TRIP-2] a ride alert that cannot start is reported', (
    tester,
  ) async {
    final app = Harness();
    app.alerts.works = false;
    final ServicePattern pattern = sampleNetwork().patterns.first;
    await app.pumpScreen(
      tester,
      JourneyScreen(Journey([Leg(pattern, 0, 1)], 0)),
    );
    await tester.tap(find.text('Start ride alert'));
    await tester.pumpAndSettle();
    expect(find.text('The alert could not start'), findsOneWidget);
    expect(find.text('Alert set'), findsNothing);
  });

  testWidgets('[TRIP-1] a start is picked, or left as it was', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, const TripsScreen());
    await tester.tap(find.text('My location'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('My location'), findsOneWidget);
    await tester.tap(find.text('My location'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), stopA);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Stop $stopA'));
    await tester.pumpAndSettle();
    expect(find.text('My location'), findsNothing);
    expect(find.text('Stop $stopA'), findsOneWidget);
    await tester.tap(find.text('Choose a destination'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), stopF);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Stop $stopF'));
    await tester.pumpAndSettle();
    expect(find.textContaining('One change'), findsWidgets);
    expect(find.textContaining('Direct'), findsNothing);
  });

  testWidgets('[ALERT-1] the lead times to choose from', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, const Scaffold(body: SettingsScreen()));
    await tester.tap(find.byIcon(Icons.arrow_drop_down).last);
    await tester.pumpAndSettle();
    final Set<String> offered = {
      for (final Text text
          in tester
              .widgetList(find.textContaining('min before'))
              .whereType<Text>())
        text.data!,
    };
    expect(offered, {for (final m in _leads) '$m min before'});
  });

  testWidgets('[DATA-2] a position off the earth is not used', (tester) async {
    List<double> fix = const [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      platformChannel,
      (call) async => fix,
    );
    const location = AndroidLocation();
    for (final (answer, place) in [
      (const [_beyond], null),
      (const [_beyond, 0.0], null),
      (const [0.0, _edgeLongitude + 1], null),
      (
        const [_edgeLatitude, _edgeLongitude],
        const GeoPoint(_edgeLatitude, _edgeLongitude),
      ),
    ]) {
      fix = answer;
      expect(await location.current(), place, reason: '$answer');
    }
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      platformChannel,
      null,
    );
  });

  test('[DATA-4] stops without a code or a name are left out', () {
    final data = jsonDecode(bundle) as Map<String, Object?>;
    final List<Object?> rows = [
      ...data['stops']! as List<Object?>,
      ['', 'No code', '', baseLatitude, baseLongitude],
      ['9', '', '', baseLatitude, baseLongitude],
    ];
    final BundledData read = parseBundle(jsonEncode({...data, 'stops': rows}));
    expect(read.network.stops.keys, isNot(contains('')));
    expect(read.network.stops.keys, isNot(contains('9')));
  });

  test('[DATA-3] a saved copy without stops is not used', () async {
    final store = MemoryStore();
    await store.write(
      networkCacheName,
      jsonEncode({
        'fetched': monday.toIso8601String(),
        'stops': <Object>[],
        'routes': [
          {
            'ServiceNo': '5',
            'Direction': 1,
            'BusStopCode': '1',
            'StopSequence': 1,
          },
        ],
      }),
    );
    final repository = NetworkRepository(
      () async => parseBundle(bundle),
      store,
      clock: fixedClock,
    );
    expect((await repository.network()).stops, isNotEmpty);
    expect(repository.origin, NetworkOrigin.bundled);
  });

  testWidgets('[STOP-3] a service opens on its first direction', (
    tester,
  ) async {
    final app = Harness();
    await app.pumpScreen(tester, const ServiceScreen('1'));
    expect(find.text('To Stop $stopD'), findsOneWidget);
    expect(find.text('To Stop $stopA'), findsOneWidget);
    final first =
        tester.widgetList<ListTile>(find.byType(ListTile)).first.title! as Text;
    expect(first.data, 'Stop $stopA');
  });

  test('[DATA-3] a saved copy without routes is not used', () async {
    final store = MemoryStore();
    await store.write(
      networkCacheName,
      jsonEncode({
        'fetched': monday.toIso8601String(),
        'stops': [
          {
            'BusStopCode': '1',
            'Latitude': baseLatitude,
            'Longitude': baseLongitude,
          },
        ],
        'routes': <Object>[],
      }),
    );
    final repository = NetworkRepository(
      () async => parseBundle(bundle),
      store,
      clock: fixedClock,
    );
    expect((await repository.network()).patterns, isNotEmpty);
    expect(repository.origin, NetworkOrigin.bundled);
  });
}
