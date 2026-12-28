import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/geo_path.dart';
import 'package:opentransit_sg/domain/notice.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/domain/tracking.dart';
import 'package:opentransit_sg/platform/android_bridge.dart';
import 'package:opentransit_sg/platform/map_files.dart';
import 'package:opentransit_sg/ui/arrival_chip.dart';
import 'package:opentransit_sg/ui/banners.dart';
import 'package:opentransit_sg/ui/map/map_screen.dart';
import 'package:opentransit_sg/ui/stop_screen.dart';
import 'package:opentransit_sg/ui/trips_screen.dart';

import '../support/app_harness.dart';
import '../support/fake_map.dart';
import '../support/fakes.dart';
import '../support/sample.dart';

const Duration _soon = Duration(minutes: 3);
const List<double> _steps = [12, 24, 36];
const int _bytes = 4;

/// Notices that never arrive.
class _Silent implements NoticeSource {
  @override
  Future<List<ServiceNotice>> notices() =>
      Completer<List<ServiceNotice>>().future;
}

/// A position that comes when the test says so.
class _Later extends FakeLocation {
  final Completer<GeoPoint?> answer = Completer();

  @override
  Future<GeoPoint?> current() => answer.future;
}

/// An asset of four bytes in place of the map.
class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData(_bytes);
}

IconData? _iconOf(WidgetTester tester, String text) => tester
    .widget<InfoBanner>(
      find.ancestor(
        of: find.textContaining(text),
        matching: find.byType(InfoBanner),
      ),
    )
    .icon;

void main() {
  testWidgets('[NOTICE-1] each notice has the sign of its kind', (
    tester,
  ) async {
    final app = Harness(isDemo: true);
    app.network.origin = NetworkOrigin.bundled;
    app.notices.value = [
      const ServiceNotice(NoticeKind.train, 'NEL', 'Delays'),
      const ServiceNotice(NoticeKind.flood, 'Ponding', 'Road'),
    ];
    await app.pumpApp(tester);
    expect(_iconOf(tester, 'NEL'), Icons.train);
    expect(_iconOf(tester, 'Ponding'), Icons.water_damage_outlined);
    final SemanticsHandle semantics = tester.ensureSemantics();
    expect(
      find.bySemanticsLabel('Demo data. Arrival times are made up.'),
      findsOneWidget,
    );
    semantics.dispose();
    await unmount(tester);
  });

  testWidgets('[STOP-1] the bar has a step for each level', (tester) async {
    final app = Harness(isDemo: true);
    app.arrivals.answer = (stop) => boardOf(stop, [
      for (final crowd in const [
        CrowdLevel.seatsAvailable,
        CrowdLevel.standingAvailable,
        CrowdLevel.limitedStanding,
      ])
        arrivalIn(_soon, vehicle: VehicleInfo(crowd: crowd)),
    ]);
    await app.pumpScreen(tester, const StopScreen(stopA));
    expect([
      for (final Element bar
          in find
              .descendant(
                of: find.byType(ArrivalChip),
                matching: find.byType(Container),
              )
              .evaluate())
        bar.size!.width,
    ], _steps);
    expect(find.textContaining('Demo data'), findsOneWidget);
    final SemanticsHandle semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel(RegExp('Wheelchair')), findsNothing);
    semantics.dispose();
    await unmount(tester);
  });

  testWidgets('[DATA-3] the screens are told when parts have loaded', (
    tester,
  ) async {
    final app = Harness()..noticeSource = _Silent();
    final List<bool> seen = [];
    app.model.addListener(() => seen.add(app.model.network != null));
    unawaited(app.model.load());
    await tester.pump();
    expect(seen.first, isFalse);
    expect(seen.last, isTrue);
  });

  testWidgets('[HOME-3] a map without its layers yet is left alone', (
    tester,
  ) async {
    final app = Harness(mapStyle: '/data/sg.pmtiles');
    app.location.fixes = [pointAt(0)];
    final map = FakeMap.install();
    await app.pumpScreen(tester, const MapScreen());
    await tester.tap(find.byTooltip('Centre on my location'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(map.sources, isEmpty);
    await unmount(tester);
  });

  testWidgets('[HOME-3] a map that is not there ignores the button', (
    tester,
  ) async {
    final app = Harness();
    app.location.fixes = [pointAt(0)];
    await app.pumpScreen(tester, const MapScreen());
    await tester.tap(find.byTooltip('Centre on my location'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('[HOME-3] a position after the map has closed is dropped', (
    tester,
  ) async {
    final location = _Later();
    final app = Harness()..locationPort = location;
    await app.pumpScreen(tester, const MapScreen());
    await tester.tap(find.byTooltip('Centre on my location'));
    await unmount(tester);
    location.answer.complete(pointAt(0));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('[TRIP-1] no message stands beside a route', (tester) async {
    final app = Harness();
    app.location.fixes = [pointAt(0)];
    await app.pumpScreen(tester, const TripsScreen());
    await tester.tap(find.text('Choose a destination'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), stopD);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Stop $stopD'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Direct'), findsWidgets);
    expect(find.text('No bus route found'), findsNothing);
  });

  testWidgets('[DATA-2] a position of three numbers is not used', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      platformChannel,
      (call) async => [1.0, 1.0, 1.0],
    );
    expect(await const AndroidLocation().current(), isNull);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      platformChannel,
      null,
    );
  });

  test('[MAP-1] the map is copied where there is no folder yet', () async {
    final Directory root = Directory.systemTemp.createTempSync('tiles');
    final folder = Directory('${root.path}/a/b');
    final String path = await installTiles(folder, bundle: _Bundle());
    expect(File(path).lengthSync(), _bytes);
    File(path).writeAsBytesSync([0]);
    await installTiles(folder, bundle: _Bundle());
    expect(File(path).lengthSync(), _bytes);
    root.deleteSync(recursive: true);
  });

  test('[MAP-2] a bus to another end of its service is another bus', () {
    final tracker = VehicleTracker();
    final GeoPoint here = pointAt(0);
    final int first = tracker
        .update(boardOf(stopA, [arrivalIn(_soon, position: here)]))
        .single
        .id;
    final next = Arrival(
      const Trip('1', destinationCode: stopA),
      ArrivalTiming(monday.add(_soon)),
      position: here,
    );
    expect(tracker.update(boardOf(stopA, [next])).single.id, isNot(first));
    expect(PathPosition(here, 0).bearing, 0);
  });
}
