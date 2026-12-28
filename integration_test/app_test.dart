import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/composition.dart';
import 'package:opentransit_sg/main.dart' as app;
import 'package:opentransit_sg/ui/app.dart';
import 'package:opentransit_sg/ui/app_model.dart';

import 'features.dart';
import 'steps.dart';

/// End to end runs on a phone without Google services. Run with
/// `--dart-define=DEMO=true`.
const Duration _settle = Duration(seconds: 2);
const String _stopCode = '83139';
const String _stopName = 'After Joo Chiat Place';

/// The alert service starts the code here, as main.dart is not the app.
@pragma('vm:entry-point')
Future<void> alertMain(List<String> arguments) => app.alertMain(arguments);

Future<void> _start(WidgetTester tester) async {
  final model = AppModel(await buildServices());
  await model.load();
  await tester.pumpWidget(TransitApp(model));
  await until(tester, find.text('Favourites'));
}

Future<void> _openStop(WidgetTester tester) async {
  await tap(tester, find.byTooltip('Search'));
  await until(tester, find.byType(TextField));
  await tester.enterText(find.byType(TextField), _stopCode);
  await tap(tester, find.byIcon(Icons.directions_bus));
  await until(tester, find.textContaining('min'));
}

void main() {
  final IntegrationTestWidgetsFlutterBinding _ =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  featureTests();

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
    await tap(tester, find.byIcon(Icons.star_border));
    await tap(tester, find.text('All day'));
    await back(tester);
    await back(tester);
    await tap(tester, find.text(_stopName));
    await tap(tester, find.byIcon(Icons.star));
    await tap(tester, find.text('Remove from favourites'));
    expect(find.byIcon(Icons.star_border), findsOneWidget);
  });

  testWidgets('[MAP-1] the map draws and keeps running', (tester) async {
    await _start(tester);
    await tester.tap(find.byIcon(Icons.map));
    await until(tester, find.text('Choose a bus on the map'));
    await tester.pump(_settle);
    expect(tester.takeException(), isNull);
  });

  testWidgets('[ALERT-1] an alert starts and can be stopped', (tester) async {
    await _start(tester);
    await _openStop(tester);
    await tap(tester, find.byTooltip('Alert when near'));
    await tap(tester, find.text('Alert when near'));
    await until(tester, find.text('Alert set'));
    await back(tester);
    await back(tester);
    await tap(tester, find.text('Stop alert'));
    expect(find.text('An alert is running'), findsNothing);
  });

  testWidgets('[PRIV-1] the about screen names the sources', (tester) async {
    await _start(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await until(tester, find.text('About'));
    await tester.tap(find.text('About'));
    await until(tester, find.textContaining('OpenStreetMap'));
    expect(find.textContaining('LTA does not make'), findsOneWidget);
  });
}
