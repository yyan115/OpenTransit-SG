import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:opentransit_sg/ui/about_screen.dart';
import 'package:opentransit_sg/ui/arrival_chip.dart';
import 'package:opentransit_sg/ui/home_screen.dart';
import 'package:opentransit_sg/ui/live_board.dart';
import 'package:opentransit_sg/ui/map/map_screen.dart';
import 'package:opentransit_sg/ui/service_screen.dart';
import 'package:opentransit_sg/ui/settings_screen.dart';
import 'package:opentransit_sg/ui/stop_screen.dart';
import 'package:opentransit_sg/ui/trips_screen.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';
import '../support/sample.dart';

const int _twice = 2;
const Duration _soon = Duration(minutes: 3);
const Duration _almost = Duration(seconds: 19);
const Duration _moment = Duration(seconds: 1);
const Duration _long = Duration(seconds: 41);
const int _levels = 8;

Future<void> _lifecycle(WidgetTester tester, AppLifecycleState state) async {
  tester.binding.handleAppLifecycleStateChanged(state);
  await tester.pump();
}

/// Passes through the states between shown and hidden, as Android does.
Future<void> _hide(WidgetTester tester) async {
  await _lifecycle(tester, AppLifecycleState.inactive);
  await _lifecycle(tester, AppLifecycleState.hidden);
}

Future<void> _show(WidgetTester tester) async {
  await _lifecycle(tester, AppLifecycleState.inactive);
  await _lifecycle(tester, AppLifecycleState.resumed);
}

Widget _board(String stop, {bool active = true}) => LiveBoard(
  stopCode: stop,
  active: active,
  builder: (context, model) => Text(model.board?.stopCode ?? ''),
);

/// A location that answers when the test says so.
class _Later extends FakeLocation {
  final Completer<GeoPoint?> answer = Completer();

  @override
  Future<GeoPoint?> current() => answer.future;
}

void main() {
  testWidgets('[STOP-1] a board is asked every twenty seconds', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, _board(stopA));
    expect(app.arrivals.asked, [stopA]);
    await tester.pump(_almost);
    expect(app.arrivals.asked, hasLength(1));
    await tester.pump(_moment);
    expect(app.arrivals.asked, hasLength(_twice));
    await unmount(tester);
    await tester.pump(_long);
    expect(app.arrivals.asked, hasLength(_twice));
  });

  testWidgets('[STOP-1] a hidden app asks for nothing', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, _board(stopA));
    await _hide(tester);
    final int asked = app.arrivals.asked.length;
    await tester.pump(_long);
    expect(app.arrivals.asked, hasLength(asked));
    await _show(tester);
    await tester.pump();
    expect(app.arrivals.asked.length, greaterThan(asked));
    await unmount(tester);
  });

  testWidgets('[STOP-1] a board follows its stop', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, _board(stopA));
    await app.pumpScreen(tester, _board(stopB));
    expect(app.arrivals.asked.last, stopB);
    await app.pumpScreen(tester, _board(stopB, active: false));
    final int asked = app.arrivals.asked.length;
    await tester.pump(_long);
    expect(app.arrivals.asked, hasLength(asked));
    await unmount(tester);
  });

  testWidgets('[HOME-1] a section is built when it is first opened', (
    tester,
  ) async {
    final app = Harness();
    await app.pumpApp(tester);
    expect(find.byType(MapScreen, skipOffstage: false), findsNothing);
    expect(find.byType(TripsScreen, skipOffstage: false), findsNothing);
    expect(find.byType(SettingsScreen, skipOffstage: false), findsNothing);
    await tester.tap(find.byIcon(Icons.map));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.home));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<MapScreen>(find.byType(MapScreen, skipOffstage: false))
          .active,
      isFalse,
    );
    await unmount(tester);
  });

  testWidgets('[HOME-3] one search for the position at a time', (tester) async {
    final app = Harness();
    final location = _Later();
    await app.pumpScreen(tester, const Scaffold(body: HomeScreen()));
    expect(find.text('Location is not available'), findsNothing);
    await unmount(tester);
    final slow = Harness()..locationPort = location;
    await slow.pumpScreen(tester, const Scaffold(body: HomeScreen()));
    final Finder button = find.widgetWithText(
      FilledButton,
      'Find stops near me',
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    await tester.tap(button);
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    location.answer.complete(pointAt(0));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    await unmount(tester);
  });

  testWidgets('[TRIP-1] no message before a trip is asked for', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, const TripsScreen());
    expect(find.text('No bus route found'), findsNothing);
    expect(find.text('Location is not available'), findsNothing);
    expect(find.byIcon(Icons.trip_origin), findsOneWidget);
    expect(find.byIcon(Icons.place), findsOneWidget);
  });

  testWidgets('[STOP-4] only wheelchair buses when asked', (tester) async {
    final app = Harness();
    app.store.chosen = const AppSettings(wheelchairOnly: true);
    app.arrivals.answer = (stop) => boardOf(stop, [
      arrivalIn(_soon),
      arrivalIn(_soon, service: '2', vehicle: const VehicleInfo()),
    ]);
    await app.pumpScreen(tester, const StopScreen(stopC));
    expect(find.byType(ArrivalChip), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[HOME-2] the menu marks the group of the stop', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, const StopScreen(stopA));
    expect(find.byIcon(Icons.star_border), findsOneWidget);
    await tester.tap(find.byType(FavouriteButton));
    await tester.pumpAndSettle();
    expect(find.text('Remove from favourites'), findsNothing);
    await tester.tap(find.text('Morning'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star), findsOneWidget);
    expect(app.store.saved.groupOf(stopA), FavouriteGroup.morning);
    await tester.tap(find.byType(FavouriteButton));
    await tester.pumpAndSettle();
    expect(
      [
        for (final item in tester.widgetList(
          find.bySubtype<CheckedPopupMenuItem<Object?>>(),
        ))
          (item as CheckedPopupMenuItem<Object?>).checked,
      ],
      [false, true, false],
    );
    await unmount(tester);
  });

  testWidgets('[EXTRA-3] a backup that is not saved is reported', (
    tester,
  ) async {
    final app = Harness();
    app.files.works = false;
    await app.pumpScreen(tester, const Scaffold(body: SettingsScreen()));
    await tester.tap(find.text('Back up favourites'));
    await tester.pumpAndSettle();
    expect(find.text('Backup was not saved'), findsOneWidget);
    expect(find.text('Backup saved'), findsNothing);
  });

  testWidgets('[EXTRA-3] a restored backup is confirmed', (tester) async {
    final app = Harness();
    app.files.toOpen = '{"version":1}';
    await app.pumpScreen(tester, const Scaffold(body: SettingsScreen()));
    await tester.tap(find.text('Restore a backup'));
    await tester.pumpAndSettle();
    expect(find.text('Backup restored'), findsOneWidget);
  });

  testWidgets('[ALERT-1] an alert that cannot start is reported', (
    tester,
  ) async {
    final app = Harness();
    app.alerts.works = false;
    await app.pumpScreen(tester, const StopScreen(stopA));
    await tester.tap(find.byTooltip('Alert when near').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alert when near'));
    await tester.pumpAndSettle();
    expect(find.text('The alert could not start'), findsOneWidget);
    expect(app.model.alertRunning, isFalse);
    await unmount(tester);
  });

  testWidgets('[PRIV-1] a demo build does not name LTA data', (
    tester,
  ) async {
    await Harness(isDemo: true).pumpScreen(tester, const AboutScreen());
    expect(find.textContaining('LTA DataMall'), findsNothing);
    await unmount(tester);
    await Harness().pumpScreen(tester, const AboutScreen());
    expect(find.textContaining('LTA DataMall'), findsOneWidget);
  });

  testWidgets('[STOP-3] directions of a service are numbered', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, const ServiceScreen('1'));
    expect(find.text('1'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('5'), findsNothing);
  });

  test('[STOP-1] each crowd level has its colour in both themes', () {
    final Set<Color> colours = {
      for (final level in CrowdLevel.values)
        for (final brightness in Brightness.values)
          crowdColor(level, brightness),
    };
    expect(colours, hasLength(_levels));
  });

  testWidgets('[STOP-1] a chip says what kind of bus comes', (tester) async {
    final app = Harness();
    app.arrivals.answer = (stop) => boardOf(stop, [
      arrivalIn(_soon, monitored: false),
    ]);
    await app.pumpScreen(tester, const StopScreen(stopA));
    final SemanticsHandle semantics = tester.ensureSemantics();
    expect(find.byIcon(Icons.accessible), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Wheelchair.*Timetable time')),
      findsOneWidget,
    );
    final Text time = tester.widget(find.text('3 min'));
    expect(time.style?.fontStyle, FontStyle.italic);
    semantics.dispose();
    await unmount(tester);
  });
}
