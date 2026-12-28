import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/l10n/app_localizations.dart';
import 'package:opentransit_sg/ui/app.dart';
import 'package:opentransit_sg/ui/app_model.dart';
import 'package:opentransit_sg/ui/services.dart';

import 'fakes.dart';
import 'sample.dart';

/// The app with every outside part replaced by a fake.
class Harness {
  new({this.isDemo = false, this.mapStyle});

  final bool isDemo;
  final String? mapStyle;
  final FakeArrivals arrivals = FakeArrivals();
  final FakeNetwork network = FakeNetwork();
  final FakeNotices notices = FakeNotices();
  final FakeUserStore store = FakeUserStore();
  final FakeLocation location = FakeLocation();
  final FakeAlerts alerts = FakeAlerts();
  final FakeHomeScreen home = FakeHomeScreen();
  final FakeFiles files = FakeFiles();
  final List<String> reported = [];
  DateTime now = monday;

  /// Used in place of [location] when set before the first screen.
  LocationPort? locationPort;

  /// Used in place of [notices] when set before the first screen.
  NoticeSource? noticeSource;

  late final AppServices services = AppServices(
    DataServices(arrivals, network, noticeSource ?? notices, store),
    DeviceServices(locationPort ?? location, alerts, home, files),
    BuildInfo(
      isDemo: isDemo,
      readLog: () async => 'log',
      clock: () => now,
      mapStyle: mapStyle,
      report: (failure) => reported.add(failure.name),
    ),
  );

  late final AppModel model = _disposedAfterTheTest();

  AppModel _disposedAfterTheTest() {
    final made = AppModel(services);
    addTearDown(made.dispose);
    return made;
  }

  Future<void> pumpApp(WidgetTester tester, {String? openStop}) async {
    await model.load();
    await tester.pumpWidget(TransitApp(model, openStop: openStop));
    await tester.pumpAndSettle();
  }

  /// One screen inside the app scope and theme.
  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    await model.load();
    await tester.pumpWidget(
      AppScope(
        notifier: model,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  NetworkOrigin get origin => network.origin;
}

/// Removes the widgets so that no timer outlives the test.
Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}
