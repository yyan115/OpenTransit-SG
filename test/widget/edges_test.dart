import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/alert_runner.dart';
import 'package:opentransit_sg/data/http_get.dart';
import 'package:opentransit_sg/data/lta_client.dart';
import 'package:opentransit_sg/domain/alert_request.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/geo_path.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/domain/search.dart';
import 'package:opentransit_sg/domain/transit.dart';
import 'package:opentransit_sg/l10n/app_localizations.dart';
import 'package:opentransit_sg/platform/android_bridge.dart';
import 'package:opentransit_sg/ui/app_model.dart';
import 'package:opentransit_sg/ui/board_model.dart';
import 'package:opentransit_sg/ui/format.dart';
import 'package:opentransit_sg/ui/home_screen.dart';
import 'package:opentransit_sg/ui/live_board.dart';
import 'package:opentransit_sg/ui/map/map_model.dart';
import 'package:opentransit_sg/ui/map/map_screen.dart';
import 'package:opentransit_sg/ui/search_screen.dart';
import 'package:opentransit_sg/ui/services.dart';
import 'package:opentransit_sg/ui/trips_screen.dart';

import '../support/app_harness.dart';
import '../support/fake_map.dart';
import '../support/fakes.dart';
import '../support/sample.dart';

const Duration _soon = Duration(minutes: 3);
const Duration _wait = Duration(seconds: 2);
const int _status = 500;
const String _files = 'plugins.flutter.io/path_provider';

/// Holds each request until the test lets it go.
class _Held implements ArrivalSource {
  final List<Completer<ArrivalBoard>> waiting = [];

  @override
  Future<ArrivalBoard> arrivals(String stopCode) {
    final Completer<ArrivalBoard> next = Completer();
    waiting.add(next);
    return next.future;
  }
}

/// A position that arrives when the test says so.
class _SlowLocation implements LocationPort {
  final Completer<GeoPoint?> fix = Completer();

  @override
  Future<GeoPoint?> current() => fix.future;
}

AppServices _with(Harness app, LocationPort location) => AppServices(
  app.services.data,
  DeviceServices(location, app.alerts, app.home, app.files),
  app.services.info,
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _show(WidgetTester tester, Harness app, Widget screen) =>
    app.pumpScreen(tester, screen);

void main() {
  test('[DATA-2] every failure has a sentence', () {
    final AppLocalizations text = lookupAppLocalizations(const Locale('en'));
    const List<TransitFailure> all = [
      NoConnection(),
      TimedOut(),
      ServerFailure(_status),
      KeyRejected(),
      KeyMissing(),
      MalformedData(),
    ];
    expect({for (final f in all) failureText(text, f)}, hasLength(all.length));
    expect(clockText(0), '00:00');
  });

  test('[DATA-2] a build without a report stays silent', () {
    final info = BuildInfo(isDemo: true, readLog: () async => '');
    info.report(const NoConnection());
    expect(info.isDemo, isTrue);
  });

  test('[DATA-2] retries wait with a real timer', () {
    fakeAsync((async) {
      var tries = 0;
      final client = LtaClient((uri, headers) {
        tries++;
        return Future<HttpReply>.error(const NoConnection());
      }, 'k');
      Object? failure;
      unawaited(
        client
            .arrivals(stopA)
            .then(
              (_) {},
              onError: (Object error) {
                failure = error;
              },
            ),
      );
      async.elapse(_wait);
      expect(tries, maxAttempts);
      expect(failure, isA<NoConnection>());
      expect(const HttpReply(1, '').body, isEmpty);
    });
  });

  test('[MAP-2] a path of one place projects onto it', () {
    final dot = GeoPath([pointAt(0), pointAt(0)]);
    expect(dot.distanceAlong(pointAt(1)), 0);
    expect(TripEnd.of(const ServiceResult('1')), isNull);
  });

  test('[MAP-2] the map keeps to its stop', () {
    final model = MapModel(sampleNetwork(), clock: fixedClock)
      ..select(stopD)
      ..onBoard(boardOf(stopA, [arrivalIn(_soon, position: pointAt(0))]));
    expect(model.buses, isEmpty);
    expect(model.pathOf('1'), isNotNull);
    model.select(null);
    expect(model.pathOf('2'), isNotNull);
    expect(model.pathOf(null), isNull);
    model.follow(null);
    expect(model.followedAt(monday), isNull);
    model.dispose();
  });

  test('[DATA-1] a closed board ignores late answers', () async {
    final source = _Held();
    final good = BoardModel(source, stopA);
    final Future<void> first = good.refresh();
    good.dispose();
    source.waiting.single.complete(boardOf(stopA, []));
    await first;
    expect(good.board, isNull);
    final bad = BoardModel(source, stopA);
    final Future<void> second = bad.refresh();
    bad.dispose();
    source.waiting.last.completeError(const TimedOut());
    await second;
    expect(bad.failure, isNull);
    bad.start();
    expect(bad.running, isFalse);
  });

  testWidgets('[DATA-1] a hidden app stops asking', (tester) async {
    final app = Harness();
    await _show(
      tester,
      app,
      LiveBoard(
        stopCode: stopA,
        builder: (context, model) => Text(model.stopCode),
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await _show(
      tester,
      app,
      LiveBoard(
        stopCode: stopB,
        builder: (context, model) => Text(model.stopCode),
      ),
    );
    expect(find.text(stopB), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('[HOME-3] a late position after leaving is dropped', (
    tester,
  ) async {
    for (final Widget screen in const [HomeScreen(), TripsScreen()]) {
      final port = _SlowLocation();
      final model = AppModel(_with(Harness(), port));
      addTearDown(model.dispose);
      await model.load();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        AppScope(
          notifier: model,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (screen is HomeScreen) {
        await tester.tap(find.text('Find stops near me'));
      } else {
        await tester.tap(find.text('Choose a destination'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), stopD);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Stop $stopD').last);
        await tester.pumpAndSettle();
      }
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      port.fix.complete(null);
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('[TRIP-1] a start alone plans nothing', (tester) async {
    final app = Harness();
    await _show(tester, app, const TripsScreen());
    await _tap(tester, find.text('My location'));
    await tester.enterText(find.byType(TextField), stopF);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Stop $stopF').last);
    await _tap(tester, find.text('Choose a destination'));
    await tester.enterText(find.byType(TextField), stopA);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Stop $stopA').last);
    expect(find.text('No bus route found'), findsOneWidget);
  });

  testWidgets('[SEARCH-1] a place in an empty town opens nothing', (
    tester,
  ) async {
    final app = Harness()..network.value = TransitNetwork(const [], const []);
    await _show(tester, app, const SearchScreen());
    await tester.enterText(find.byType(TextField), 'mall');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Sample Mall'));
    expect(find.byType(SearchScreen), findsOneWidget);
  });

  testWidgets('[MAP-1] a map that loads early waits', (tester) async {
    final map = FakeMap.install();
    final app = Harness(mapStyle: '/x.pmtiles');
    await tester.pumpWidget(
      AppScope(
        notifier: app.model,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: MapScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await app.model.load();
    await tester.pump();
    await tester.pump();
    map
      ..loadStyle()
      ..tap('stops', stopA)
      ..tap('nothing', stopA);
    await tester.pump(_wait);
    await unmount(tester);
    expect(app.location.asked, 0);
  });

  testWidgets('[ALERT-1] the alert builds its own services', (tester) async {
    final List<String> calls = [];
    tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(
        const MethodChannel(_files),
        (call) async => '/nonexistent',
      )
      ..setMockMethodCallHandler(alertChannel, (call) async {
        calls.add(call.method);
        return null;
      });
    await tester.runAsync(
      () => runAlert([const RideRequest('none', 1, 0, 1).encode()]),
    );
    expect(calls, contains('done'));
    expect(platformChannel.name, isNot(alertChannel.name));
    expect(FakeNetwork().origin, NetworkOrigin.lta);
  });
}
