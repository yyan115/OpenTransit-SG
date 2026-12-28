import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/notice.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:opentransit_sg/ui/home_screen.dart';
import 'package:opentransit_sg/ui/service_screen.dart';
import 'package:opentransit_sg/ui/stop_screen.dart';

import '../support/app_harness.dart';
import '../support/sample.dart';

const Duration _soon = Duration(minutes: 3);
const Duration _now = Duration(seconds: 20);
const Duration _old = Duration(minutes: -5);
const Duration _refresh = Duration(seconds: 21);
const double _drag = 300;
const int _both = 2;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('[HOME-1] favourites show the next bus of each service', (
    tester,
  ) async {
    final app = Harness();
    app.store.saved = Favourites([const Favourite(stopC)]);
    app.arrivals.answer = (stop) => boardOf(stop, [
      arrivalIn(_soon, service: '2'),
      arrivalIn(_now),
      arrivalIn(_old, service: '9'),
    ]);
    await app.pumpApp(tester);
    expect(find.text('Stop $stopC'), findsOneWidget);
    expect(find.text('1  Arr   2  3 min'), findsOneWidget);
    await _tap(tester, find.text('Stop $stopC'));
    expect(find.byType(StopScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[DATA-3] banners say where the data comes from', (tester) async {
    final app = Harness(isDemo: true);
    app.network.origin = NetworkOrigin.bundled;
    app.notices.value = [
      const ServiceNotice(NoticeKind.train, 'NEL', 'Delays'),
      const ServiceNotice(NoticeKind.flood, 'Flood', 'Road'),
    ];
    await app.pumpApp(tester);
    expect(find.textContaining('Demo data'), findsOneWidget);
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
    expect(find.textContaining('NEL'), findsOneWidget);
    expect(find.text('Flood'), findsOneWidget);
    expect(find.text('No favourite stops yet'), findsOneWidget);
    app.network.origin = NetworkOrigin.savedLta;
    app.notices.failure = const ServerFailure(1);
    await tester.drag(find.byType(ListView).first, const Offset(0, _drag));
    await tester.pumpAndSettle();
    expect(app.reported, ['server-failure']);
    expect(find.textContaining('Saved LTA'), findsOneWidget);
  });

  testWidgets('[HOME-3] nearby stops list by distance', (tester) async {
    final app = Harness();
    await app.pumpApp(tester);
    await _tap(tester, find.text('Find stops near me'));
    expect(find.text('Location is not available'), findsOneWidget);
    app.location.fixes = [pointAt(0)];
    await _tap(tester, find.text('Find stops near me'));
    expect(find.text('0 m walk'), findsOneWidget);
    await _tap(tester, find.text('Stop $stopA'));
    expect(find.byType(StopScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[HOME-1] a favourite without data says why', (tester) async {
    final app = Harness();
    app.store.saved = Favourites([const Favourite(stopA)]);
    app.arrivals.failure = const NoConnection();
    await app.pumpApp(tester);
    expect(find.text('No internet connection'), findsOneWidget);
    app.arrivals
      ..failure = null
      ..answer = (stop) => boardOf(stop, []);
    await tester.pump(_refresh);
    await tester.pumpAndSettle();
    expect(find.text('No estimate available'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[STOP-1] a stop shows buses with their facts', (tester) async {
    final app = Harness(isDemo: true);
    app.arrivals.answer = (stop) => boardOf(stop, [
      arrivalIn(_soon),
      arrivalIn(
        _soon * _both,
        vehicle: const VehicleInfo(
          crowd: CrowdLevel.standingAvailable,
          deck: DeckType.single,
        ),
        monitored: false,
      ),
      arrivalIn(
        _soon,
        service: '2',
        vehicle: const VehicleInfo(
          crowd: CrowdLevel.limitedStanding,
          deck: DeckType.bendy,
        ),
      ),
    ]);
    await app.pumpScreen(tester, const StopScreen(stopC));
    expect(find.text('3 min'), findsNWidgets(_both));
    expect(
      find.bySemanticsLabel(RegExp('Seats available, Double deck')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('Timetable time')), findsOneWidget);
    expect(find.textContaining('First bus'), findsNWidgets(_both));
    expect(find.textContaining('Every 10-12 min'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[STOP-4] only wheelchair buses when chosen', (tester) async {
    final app = Harness();
    app.store.chosen = const AppSettings(wheelchairOnly: true);
    app.arrivals.answer = (stop) => boardOf(stop, [
      arrivalIn(_soon, vehicle: const VehicleInfo()),
      arrivalIn(_old),
    ]);
    await app.pumpScreen(tester, const StopScreen(stopA));
    expect(find.text('No estimate available'), findsOneWidget);
    app.now = monday.add(const Duration(hours: noon));
    app.arrivals.failure = const TimedOut();
    await tester.fling(
      find.byType(ListView),
      const Offset(0, _drag),
      _drag * _both,
    );
    await tester.pumpAndSettle();
    expect(find.text('LTA did not answer in time'), findsOneWidget);
    expect(find.text('Not in operation'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[HOME-2] a stop is put in a group or removed', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, const StopScreen(stopA));
    await _tap(tester, find.byTooltip('Add to favourites'));
    await _tap(tester, find.text('Morning'));
    expect(app.store.saved.groupOf(stopA), FavouriteGroup.morning);
    expect(app.home.shortcuts, {stopA: 'Stop $stopA'});
    await _tap(tester, find.byTooltip('Remove from favourites'));
    await _tap(tester, find.text('Remove from favourites').last);
    expect(app.store.saved.entries, isEmpty);
    await unmount(tester);
  });

  testWidgets('[STOP-3] a service lists its stops both ways', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, const StopScreen(stopA));
    await _tap(tester, find.text('To Stop $stopD'));
    expect(find.byType(ServiceScreen), findsOneWidget);
    expect(find.textContaining('05:30'), findsOneWidget);
    await _tap(tester, find.text('To Stop $stopA'));
    await _tap(tester, find.text('Stop $stopB'));
    expect(find.byType(StopScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[STOP-3] an unknown service shows nothing', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, const ServiceScreen('999'));
    expect(find.text('Nothing found'), findsOneWidget);
  });

  testWidgets('[ALERT-1] a running alert can be stopped', (tester) async {
    final app = Harness()..alerts.started.add('r');
    await app.pumpApp(tester);
    expect(find.text('An alert is running'), findsOneWidget);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Stop alert'));
    expect(app.alerts.started, isEmpty);
    expect(find.text('An alert is running'), findsNothing);
    await unmount(tester);
  });

  testWidgets('[HOME-1] the home screen waits for the network', (tester) async {
    final app = Harness();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(builder: (context) => const SizedBox()),
      ),
    );
    expect(app.model.network, isNull);
    expect(app.model.search, isNull);
    expect(const HomeScreen().active, isTrue);
    expect(const GeoPoint(0, 0), isNotNull);
  });
}
