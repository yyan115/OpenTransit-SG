import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/composition.dart';
import 'package:opentransit_sg/main.dart' as app;
import 'package:opentransit_sg/ui/app.dart';
import 'package:opentransit_sg/ui/app_model.dart';

/// End to end runs on a phone without Google services. Run with
/// `--dart-define=DEMO=true`.
const Duration _settle = Duration(seconds: 2);
const Duration _limit = Duration(seconds: 60);
const Duration _step = Duration(milliseconds: 200);
const String _stopCode = '83139';
const String _stopName = 'After Joo Chiat Place';

/// Pumps until [finder] finds something, without a fixed wait.
Future<void> _until(WidgetTester tester, Finder finder) async {
  final int steps = _limit.inMilliseconds ~/ _step.inMilliseconds;
  for (var i = 0; i < steps; i++) {
    if (finder.evaluate().isNotEmpty) {
      return;
    }
    await tester.pump(_step);
  }
  expect(finder, findsWidgets);
}

/// The alert service starts the code here, as main.dart is not the app.
@pragma('vm:entry-point')
Future<void> alertMain(List<String> arguments) => app.alertMain(arguments);

/// Waits for [finder], taps it and lets the next screen arrive.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _until(tester, finder);
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.pageBack();
  await tester.pumpAndSettle();
}

Future<void> _start(WidgetTester tester) async {
  final model = AppModel(await buildServices());
  await model.load();
  await tester.pumpWidget(TransitApp(model));
  await _until(tester, find.text('Favourites'));
}

Future<void> _openStop(WidgetTester tester) async {
  await _tap(tester, find.byTooltip('Search'));
  await _until(tester, find.byType(TextField));
  await tester.enterText(find.byType(TextField), _stopCode);
  await _tap(tester, find.byIcon(Icons.directions_bus));
  await _until(tester, find.textContaining('min'));
}

void main() {
  final IntegrationTestWidgetsFlutterBinding _ =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('[DATA-3] the app starts with the bundled network', (
    tester,
  ) async {
    await _start(tester);
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
  });

  testWidgets('[STOP-1] a searched stop shows coming buses', (tester) async {
    await _start(tester);
    await _openStop(tester);
    expect(find.text('Stop $_stopCode'), findsWidgets);
  });

  testWidgets('[HOME-1] a favourite stays on the home screen', (tester) async {
    await _start(tester);
    await _openStop(tester);
    await _tap(tester, find.byIcon(Icons.star_border));
    await _tap(tester, find.text('All day'));
    await _back(tester);
    await _back(tester);
    await _tap(tester, find.text(_stopName));
    await _tap(tester, find.byIcon(Icons.star));
    await _tap(tester, find.text('Remove from favourites'));
    expect(find.byIcon(Icons.star_border), findsOneWidget);
  });

  testWidgets('[MAP-1] the map draws and keeps running', (tester) async {
    await _start(tester);
    await tester.tap(find.byIcon(Icons.map));
    await _until(tester, find.text('Choose a bus on the map'));
    await tester.pump(_settle);
    expect(tester.takeException(), isNull);
  });

  testWidgets('[ALERT-1] an alert starts and can be stopped', (tester) async {
    await _start(tester);
    await _openStop(tester);
    await _tap(tester, find.byTooltip('Alert when near'));
    await _tap(tester, find.text('Alert when near'));
    await _until(tester, find.text('Alert set'));
    await _back(tester);
    await _back(tester);
    await _tap(tester, find.text('Stop alert'));
    expect(find.text('An alert is running'), findsNothing);
  });

  testWidgets('[PRIV-1] the about screen names the sources', (tester) async {
    await _start(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await _until(tester, find.text('About'));
    await tester.tap(find.text('About'));
    await _until(tester, find.textContaining('OpenStreetMap'));
    expect(find.textContaining('LTA does not make'), findsOneWidget);
  });
}
