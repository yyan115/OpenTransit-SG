import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/notice.dart';
import 'package:opentransit_sg/ui/app.dart';
import 'package:opentransit_sg/ui/journey_screen.dart';
import 'package:opentransit_sg/ui/search_screen.dart';
import 'package:opentransit_sg/ui/service_screen.dart';

import '../support/app_harness.dart';
import '../support/sample.dart';

const Duration _soon = Duration(minutes: 3);

/// Reads the diagnostic properties of every widget on screen.
void _describe(WidgetTester tester) {
  for (final Widget widget in tester.allWidgets) {
    expect(widget.toDiagnosticsNode().getProperties(), isNotNull);
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('[DATA-2] every widget describes itself', (tester) async {
    final app = Harness(isDemo: true);
    app.store.saved = Favourites([const Favourite(stopA)]);
    app.location.fixes = [pointAt(0)];
    app.notices.value = [const ServiceNotice(NoticeKind.train, 'NEL', 'x')];
    app.arrivals.answer = (stop) => boardOf(stop, [
      arrivalIn(_soon, position: pointAt(0)),
      arrivalIn(_soon, vehicle: const VehicleInfo()),
    ]);
    await app.pumpApp(tester, openStop: stopA);
    _describe(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    _describe(tester);
    await _tap(tester, find.byIcon(Icons.alt_route));
    await _tap(tester, find.text('Choose a destination'));
    _describe(tester);
    await tester.enterText(find.byType(TextField), stopD);
    await tester.pumpAndSettle();
    _describe(tester);
    await _tap(tester, find.text('Stop $stopD').last);
    _describe(tester);
    await _tap(tester, find.byType(Card).first);
    expect(find.byType(JourneyScreen), findsOneWidget);
    _describe(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tap(tester, find.byIcon(Icons.map));
    _describe(tester);
    await _tap(tester, find.byIcon(Icons.settings));
    await _tap(tester, find.text('About'));
    _describe(tester);
    expect(
      const RootScreen().toStringShort(),
      isNotEmpty,
    );
    await unmount(tester);
  });

  testWidgets('[STOP-3] route screens describe themselves', (tester) async {
    final app = Harness();
    await app.pumpScreen(tester, const ServiceScreen('1'));
    _describe(tester);
    await app.pumpScreen(tester, const SearchScreen());
    _describe(tester);
    await unmount(tester);
  });

  test('[DATA-2] failures can be made at run time', () {
    final List<TransitFailure Function()> makers = [
      NoConnection.new,
      TimedOut.new,
      KeyRejected.new,
      KeyMissing.new,
      MalformedData.new,
    ];
    expect({for (final make in makers) make().name}, hasLength(makers.length));
  });
}
