import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/notice.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:opentransit_sg/domain/transit.dart';
import 'package:opentransit_sg/ui/arrival_chip.dart';
import 'package:opentransit_sg/ui/home_screen.dart';
import 'package:opentransit_sg/ui/live_board.dart';
import 'package:opentransit_sg/ui/search_screen.dart';
import 'package:opentransit_sg/ui/stop_screen.dart';

import '../support/app_harness.dart';
import '../support/sample.dart';

const Duration _soon = Duration(minutes: 3);
const Duration _long = Duration(seconds: 41);
const Duration _refresh = Duration(seconds: 21);
const int _favourites = 5;
const int _shortcuts = 4;
const int _buses = 4;
const int _shown = 3;

Widget _board(String stop) => LiveBoard(
  stopCode: stop,
  builder: (context, model) => Text(model.board?.stopCode ?? ''),
);

/// The width of the crowding bar of each chip.
List<double> _bars(WidgetTester tester) => [
  for (final Element chip in find.byType(ArrivalChip).evaluate())
    tester
        .getSize(
          find.descendant(
            of: find.byWidget(chip.widget),
            matching: find.byType(Container),
          ),
        )
        .width,
];

void main() {
  testWidgets('[ALERT-1] a second alert that fails leaves the first', (
    tester,
  ) async {
    final app = Harness();
    await app.model.load();
    var told = 0;
    app.model.addListener(() => told++);
    await app.model.startAlert('{}');
    expect(told, 1);
    app.alerts.works = false;
    await app.model.startAlert('{}');
    expect(app.model.alertRunning, isTrue);
  });

  testWidgets('[EXTRA-2] four shortcuts at most are published', (tester) async {
    final app = Harness();
    app.store.saved = Favourites([
      for (var i = 0; i < _favourites; i++) Favourite('$i'),
    ]);
    var told = 0;
    app.model.addListener(() => told++);
    await app.model.load();
    expect(told, greaterThan(0));
    expect(app.home.shortcuts, hasLength(_shortcuts));
    final before = told;
    await app.model.saveSettings(const AppSettings(wheelchairOnly: true));
    expect(told, greaterThan(before));
  });

  testWidgets('[HOME-1] the app opens on its home', (tester) async {
    final app = Harness();
    await app.pumpApp(tester);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
    expect(find.text('No favourite stops yet'), findsOneWidget);
    expect(find.text('An alert is running'), findsNothing);
    expect(find.text('Location is not available'), findsNothing);
    expect(find.textContaining('Demo data'), findsNothing);
    expect(find.textContaining('Saved LTA'), findsNothing);
    expect(find.textContaining('from OpenStreetMap'), findsNothing);
    await unmount(tester);
  });

  testWidgets('[STOP-1] a board told to rest stops asking', (tester) async {
    final app = Harness();
    final shown = ValueNotifier<bool>(true);
    addTearDown(shown.dispose);
    await app.pumpScreen(
      tester,
      ValueListenableBuilder<bool>(
        valueListenable: shown,
        builder: (context, active, _) => LiveBoard(
          stopCode: stopA,
          active: active,
          builder: (context, model) => const SizedBox(),
        ),
      ),
    );
    shown.value = false;
    await tester.pump();
    final int asked = app.arrivals.asked.length;
    await tester.pump(_long);
    expect(app.arrivals.asked, hasLength(asked));
    await unmount(tester);
  });

  testWidgets('[STOP-1] a bus is read out in one sentence', (tester) async {
    final app = Harness();
    app.arrivals.answer = (stop) => boardOf(stop, [arrivalIn(_soon)]);
    await app.pumpScreen(tester, const StopScreen(stopA));
    final SemanticsHandle semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel(RegExp('Double deck')), findsWidgets);
    // The short marks on screen are not read out a second time.
    expect(find.bySemanticsLabel(RegExp('DD')), findsNothing);
    semantics.dispose();
    await unmount(tester);
  });

  testWidgets('[STOP-1] the same stop is not asked for again', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, _board(stopA));
    await app.pumpScreen(tester, _board(stopA));
    expect(app.arrivals.asked, [stopA]);
    await unmount(tester);
  });

  testWidgets('[STOP-1] a covered board stops asking', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, _board(stopA));
    final NavigatorState navigator = tester.state(find.byType(Navigator));
    final Future<void> _ = navigator.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    final int asked = app.arrivals.asked.length;
    await tester.pump(_long);
    expect(app.arrivals.asked, hasLength(asked));
    await unmount(tester);
  });

  testWidgets('[DATA-2] old arrivals stay when asking fails', (tester) async {
    final app = Harness();
    app.store.saved = Favourites([const Favourite(stopC)]);
    app.arrivals.answer = (stop) => boardOf(stop, [arrivalIn(_soon)]);
    await app.pumpScreen(tester, const Scaffold(body: HomeScreen()));
    expect(find.text('1  3 min'), findsOneWidget);
    app.arrivals.failure = const NoConnection();
    await tester.pump(_refresh);
    await tester.pump();
    expect(find.text('1  3 min'), findsOneWidget);
    expect(app.reported, contains('no-connection'));
    expect(find.text('No favourite stops yet'), findsNothing);
    await unmount(tester);
  });

  testWidgets('[STOP-1] three buses of a service are listed', (tester) async {
    final app = Harness();
    app.arrivals.answer = (stop) => boardOf(stop, [
      for (var i = 0; i < _buses; i++) arrivalIn(_soon),
    ]);
    await app.pumpScreen(tester, const StopScreen(stopA));
    expect(find.byType(ArrivalChip), findsNWidgets(_shown));
    expect(find.text('Stop $stopA'), findsWidgets);
    expect(find.text('Sample Road'), findsOneWidget);
    expect(find.textContaining('Demo data'), findsNothing);
    await unmount(tester);
  });

  testWidgets('[STOP-3] no frequency is named when there is none', (
    tester,
  ) async {
    final app = Harness();
    final TransitNetwork town = sampleNetwork();
    app.network.value = TransitNetwork(town.stops.values, town.patterns);
    app.arrivals.answer = (stop) => boardOf(stop, [arrivalIn(_soon)]);
    await app.pumpScreen(tester, const StopScreen(stopA));
    expect(find.textContaining('Every'), findsNothing);
    await unmount(tester);
  });

  testWidgets('[STOP-1] a tracked bus without access has no marks', (
    tester,
  ) async {
    final app = Harness();
    app.arrivals.answer = (stop) => boardOf(stop, [
      arrivalIn(_soon, vehicle: const VehicleInfo()),
    ]);
    await app.pumpScreen(tester, const StopScreen(stopA));
    expect(find.byIcon(Icons.accessible), findsNothing);
    expect(find.byIcon(Icons.schedule), findsNothing);
    expect(
      tester.widget<Text>(find.text('3 min')).style?.fontStyle,
      isNot(FontStyle.italic),
    );
    await unmount(tester);
  });

  testWidgets('[STOP-1] the bar grows with the crowd', (tester) async {
    final app = Harness();
    app.arrivals.answer = (stop) => boardOf(stop, [
      for (final crowd in const [
        CrowdLevel.seatsAvailable,
        CrowdLevel.standingAvailable,
        CrowdLevel.limitedStanding,
      ])
        arrivalIn(_soon, vehicle: VehicleInfo(crowd: crowd)),
    ]);
    await app.pumpScreen(tester, const StopScreen(stopA));
    final List<double> widths = _bars(tester);
    expect(widths.first, greaterThan(0));
    expect(widths[1], greaterThan(widths.first));
    expect(widths.last, greaterThan(widths[1]));
    app.arrivals.answer = (stop) => boardOf(stop, [
      arrivalIn(_soon, vehicle: const VehicleInfo()),
    ]);
    await tester.pump(_refresh);
    await tester.pump();
    expect(_bars(tester).single, 0);
    await unmount(tester);
  });

  test('[A11Y-1] colours on a light theme are the darker ones', () {
    for (final CrowdLevel level in CrowdLevel.values) {
      expect(
        crowdColor(level, Brightness.light).computeLuminance(),
        lessThan(crowdColor(level, Brightness.dark).computeLuminance()),
      );
    }
  });

  testWidgets('[NOTICE-1] a train and a flood are told apart', (tester) async {
    final app = Harness();
    app.notices.value = [
      const ServiceNotice(NoticeKind.train, 'NEL', 'Delays'),
      const ServiceNotice(NoticeKind.flood, 'Ponding', 'Road'),
    ];
    await app.pumpApp(tester);
    expect(find.text('Train disruption NEL'), findsOneWidget);
    expect(find.text('Ponding'), findsOneWidget);
    expect(find.byIcon(Icons.train), findsOneWidget);
    expect(find.byIcon(Icons.water_damage_outlined), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[SEARCH-1] the field is ready and says when nothing matches', (
    tester,
  ) async {
    final app = Harness();
    await app.pumpScreen(tester, const SearchScreen());
    expect(tester.testTextInput.isVisible, isTrue);
    expect(find.text('Nothing found'), findsNothing);
    await tester.enterText(find.byType(TextField), '1');
    await tester.pump();
    final Iterable<ListTile> tiles = tester.widgetList<ListTile>(
      find.byType(ListTile),
    );
    expect(tiles.first.subtitle, isNull);
    expect(tiles.last.subtitle, isNotNull);
    await tester.enterText(find.byType(TextField), 'qqq');
    await tester.pump();
    expect(find.text('Nothing found'), findsOneWidget);
    await unmount(tester);
  });
}
