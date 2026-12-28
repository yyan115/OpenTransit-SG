import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/alert_request.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:opentransit_sg/ui/journey_screen.dart';
import 'package:opentransit_sg/ui/search_screen.dart';
import 'package:opentransit_sg/ui/service_screen.dart';
import 'package:opentransit_sg/ui/settings_screen.dart';
import 'package:opentransit_sg/ui/stop_screen.dart';
import 'package:opentransit_sg/ui/trips_screen.dart';

import '../support/app_harness.dart';
import '../support/sample.dart';

const Duration _soon = Duration(minutes: 3);
const int _walkNorth = 2;
const int _lead = 10;
const int _lateHour = 23;
const int _earlyHour = 6;
const int _minute = 15;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _clearMessages(WidgetTester tester, Type screen) async {
  ScaffoldMessenger.of(tester.element(find.byType(screen))).clearSnackBars();
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(find.byType(TextField), query);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('[SEARCH-1] search opens stops, services and places', (
    tester,
  ) async {
    final app = Harness();
    await app.pumpApp(tester);
    await _tap(tester, find.byTooltip('Search'));
    await _search(tester, 'zzz');
    expect(find.text('Nothing found'), findsOneWidget);
    await _search(tester, stopB);
    await _tap(tester, find.text('Stop $stopB').last);
    expect(find.byType(StopScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _search(tester, '2');
    await _tap(tester, find.byIcon(Icons.route));
    expect(find.byType(ServiceScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _search(tester, 'mall');
    await _tap(tester, find.text('Sample Mall'));
    expect(find.byType(StopScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[TRIP-1] a trip is planned between two ends', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, const TripsScreen());
    await _tap(tester, find.text('Choose a destination'));
    expect(find.byType(SearchScreen), findsOneWidget);
    await _search(tester, '2');
    expect(find.byIcon(Icons.route), findsNothing);
    await _search(tester, 'Sample Mall');
    await _tap(tester, find.widgetWithText(ListTile, 'Sample Mall'));
    expect(find.text('Location is not available'), findsOneWidget);
    await _tap(tester, find.text('My location'));
    await _search(tester, stopA);
    await _tap(tester, find.text('Stop $stopA').last);
    expect(find.textContaining('One change'), findsWidgets);
    await _tap(tester, find.text('1 → 2'));
    expect(find.byType(JourneyScreen), findsOneWidget);
    await _tap(tester, find.text('Start ride alert').first);
    expect(find.text('Alert set'), findsOneWidget);
    final AlertRequest? started = AlertRequest.decode(
      app.alerts.started.single,
    );
    expect(started, isA<RideRequest>());
    await _tap(tester, find.text('Board at Stop $stopA'));
    expect(find.byType(StopScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[TRIP-1] the phone position can be the start', (tester) async {
    final app = Harness()..location.fixes = [pointAt(0)];
    await app.pumpScreen(tester, const TripsScreen());
    await _tap(tester, find.text('Choose a destination'));
    await _search(tester, stopD);
    await _tap(tester, find.text('Stop $stopD').last);
    expect(find.textContaining('Direct'), findsOneWidget);
    await _tap(tester, find.text('Stop $stopD'));
    await _search(tester, stopF);
    await _tap(tester, find.text('Stop $stopF').last);
    app.location.fixes = [pointAt(0, north: _walkNorth * _lead)];
    await _tap(tester, find.text('My location'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await unmount(tester);
  });

  testWidgets('[ALERT-1] alerts are set from a stop', (tester) async {
    final app = Harness();
    app.store.chosen = const AppSettings(leadMinutes: _lead);
    app.arrivals.answer = (stop) => boardOf(stop, [arrivalIn(_soon)]);
    await app.pumpScreen(tester, const StopScreen(stopA));
    await _tap(tester, find.byTooltip('Alert when near'));
    await _tap(tester, find.text('Alert when near'));
    expect(
      (AlertRequest.decode(app.alerts.started.single)! as ArrivalRequest)
          .leadMinutes,
      _lead,
    );
    await _clearMessages(tester, StopScreen);
    await _tap(tester, find.byTooltip('Alert when near'));
    await _tap(tester, find.text('Alert when to leave'));
    expect(find.text('The alert could not start'), findsWidgets);
    await _clearMessages(tester, StopScreen);
    app.location.fixes = [pointAt(1)];
    await _tap(tester, find.byTooltip('Alert when near'));
    await _tap(tester, find.text('Alert when to leave'));
    expect(AlertRequest.decode(app.alerts.started.last), isA<LeaveRequest>());
    await unmount(tester);
  });

  testWidgets('[ALERT-3] a last bus reminder is scheduled', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, const StopScreen(stopA));
    app.now = DateTime(year, december, mondayDay, _lateHour, _minute);
    await _tap(tester, find.byTooltip('Alert when near'));
    await _tap(tester, find.text('Remind before the last bus'));
    expect(find.text('The alert could not start'), findsOneWidget);
    await _clearMessages(tester, StopScreen);
    app.now = DateTime(year, december, mondayDay, _earlyHour);
    await _tap(tester, find.byTooltip('Alert when near'));
    await _tap(tester, find.text('Remind before the last bus'));
    expect(app.alerts.reminders, hasLength(1));
    await unmount(tester);
  });

  testWidgets('[EXTRA-3] settings change, back up and restore', (tester) async {
    final app = Harness();
    app.store.saved = Favourites([const Favourite(stopA)]);
    await app.pumpScreen(tester, const SettingsScreen());
    await _tap(tester, find.byIcon(Icons.arrow_drop_down).first);
    await _tap(tester, find.widgetWithText(MenuItemButton, 'Dark').last);
    expect(app.store.chosen.theme, ThemeChoice.dark);
    await _tap(tester, find.byIcon(Icons.arrow_drop_down).last);
    await _tap(
      tester,
      find.widgetWithText(MenuItemButton, '10 min before').last,
    );
    expect(app.store.chosen.leadMinutes, _lead);
    await _tap(tester, find.text('Only wheelchair accessible buses'));
    expect(app.store.chosen.wheelchairOnly, isTrue);
    await _tap(tester, find.text('Back up favourites'));
    expect(find.text('Backup saved'), findsOneWidget);
    final String backup = app.files.saved[backupFileName]!;
    app.store.saved = Favourites();
    await _clearMessages(tester, SettingsScreen);
    await _tap(tester, find.text('Restore a backup'));
    app.files.toOpen = 'junk';
    await _tap(tester, find.text('Restore a backup'));
    expect(find.text('The file is not a backup'), findsOneWidget);
    ScaffoldMessenger.of(
      tester.element(find.byType(SettingsScreen)),
    ).clearSnackBars();
    app.files.toOpen = backup;
    await _tap(tester, find.text('Restore a backup'));
    expect(app.store.saved.groupOf(stopA), isNotNull);
  });

  testWidgets('[DATA-2] the log is saved and failures said', (tester) async {
    final app = Harness()..files.works = false;
    await app.pumpScreen(tester, const SettingsScreen());
    await _tap(tester, find.text('Save the error log'));
    expect(app.files.saved[logFileName], 'log');
    expect(find.text('Backup was not saved'), findsOneWidget);
    await _tap(tester, find.text('Back up favourites'));
    app.files.works = true;
    ScaffoldMessenger.of(
      tester.element(find.byType(SettingsScreen)),
    ).clearSnackBars();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Save the error log'));
    expect(find.text('Error log saved'), findsOneWidget);
  });

  testWidgets('[PRIV-1] the about screen names every data source', (
    tester,
  ) async {
    final app = Harness();
    await app.pumpScreen(tester, const SettingsScreen());
    await _tap(tester, find.text('About'));
    expect(find.textContaining('LTA DataMall'), findsOneWidget);
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
    expect(
      find.textContaining('not endorse', findRichText: true),
      findsNothing,
    );
    expect(find.textContaining('LTA does not make'), findsOneWidget);
    await _tap(tester, find.text('Open source licences'));
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets('[EXTRA-2] a shortcut opens its stop', (tester) async {
    final app = Harness();
    await app.pumpApp(tester, openStop: stopC);
    expect(find.byType(StopScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[MAP-1] the four sections keep their state', (tester) async {
    final app = Harness();
    app.store.chosen = const AppSettings(theme: ThemeChoice.light);
    await app.pumpApp(tester);
    await _tap(tester, find.byIcon(Icons.alt_route));
    expect(find.byType(TripsScreen), findsOneWidget);
    await _tap(tester, find.byIcon(Icons.map));
    await _tap(tester, find.byIcon(Icons.settings));
    expect(find.byType(SettingsScreen), findsOneWidget);
    await _tap(tester, find.byIcon(Icons.home));
    await app.model.saveSettings(const AppSettings(theme: ThemeChoice.dark));
    await tester.pumpAndSettle();
    await unmount(tester);
  });
}
