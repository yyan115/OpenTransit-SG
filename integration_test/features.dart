/// Every feature on a phone, with the town in place of LTA and the real
/// location, alert service, widget, storage and map of the phone.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/composition.dart';
import 'package:opentransit_sg/data/arrival_cache.dart';
import 'package:opentransit_sg/data/bundled_network.dart';
import 'package:opentransit_sg/data/debug_log.dart';
import 'package:opentransit_sg/data/file_store.dart';
import 'package:opentransit_sg/data/lta_client.dart';
import 'package:opentransit_sg/data/network_repository.dart';
import 'package:opentransit_sg/data/user_data.dart';
import 'package:opentransit_sg/domain/alert_request.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:opentransit_sg/main.dart' show alertMain;
import 'package:opentransit_sg/ui/app.dart';
import 'package:opentransit_sg/ui/app_model.dart';
import 'package:opentransit_sg/ui/arrival_chip.dart';
import 'package:opentransit_sg/ui/services.dart';

import 'steps.dart';
import 'town.dart';

const Duration _refreshes = Duration(seconds: 25);
const Duration _loads = Duration(seconds: 1);
const int _asksInTime = 3;
const int _third = 2;

/// The app with the town in place of LTA, and its parts.
class _Town {
  new(this.model, this.lta, this.log);

  final AppModel model;
  final TownLta lta;
  final DebugLog log;
}

Future<_Town> _town(WidgetTester tester, {List<Favourite>? saved}) async {
  final AppServices phone = await buildServices();
  final Directory folder = Directory.systemTemp.createTempSync('town');
  final store = FileStore(folder);
  final user = UserData(store);
  await user.saveFavourites(Favourites(saved ?? const []));
  final log = DebugLog(store);
  final lta = TownLta();
  final client = LtaClient(lta.get, 'test');
  final network = NetworkRepository(
    () async => parseBundle(townBundle()),
    store,
    lta: client,
  );
  final model = AppModel(
    AppServices(
      DataServices(ArrivalCache(client), network, client, user),
      phone.device,
      BuildInfo(
        isDemo: false,
        readLog: log.read,
        mapStyle: phone.info.mapStyle,
        report: (failure) => log.add(failure.name),
      ),
    ),
  );
  await model.load();
  await tester.pumpWidget(TransitApp(model));
  await until(tester, find.text('Favourites'));
  return _Town(model, lta, log);
}

Future<void> _search(WidgetTester tester, String query) async {
  await tap(tester, find.byTooltip('Search'));
  await until(tester, find.byType(TextField));
  await tester.enterText(find.byType(TextField), query);
  await tester.pumpAndSettle();
}

Future<void> _openStop(WidgetTester tester, String code) async {
  await _search(tester, code);
  await tap(tester, find.text('Town Stop ${code.substring(code.length - 1)}'));
}

Future<void> _alert(WidgetTester tester, String choice) async {
  await tap(tester, find.byTooltip('Alert when near'));
  await tap(tester, find.text(choice).last);
  await until(tester, find.text('Alert set'));
}

/// Favourites of the group of the present time lead the others.
void _homeFeatures() {
  testWidgets('[HOME-2] favourites of this time of day lead', (tester) async {
    final FavouriteGroup now = Favourites.groupAt(DateTime.now());
    await _town(
      tester,
      saved: [
        Favourite(townStops[1]),
        Favourite(townStops[_third], group: now),
      ],
    );
    await until(tester, find.text('Town Stop 3'));
    if (now != FavouriteGroup.always) {
      expect(
        tester.getTopLeft(find.text('Town Stop 3')).dy,
        lessThan(tester.getTopLeft(find.text('Town Stop 2')).dy),
      );
    }
    expect(find.text('Town Stop 2'), findsOneWidget);
  });

  testWidgets('[HOME-3] [NOTICE-1] nearby stops and disruptions', (
    tester,
  ) async {
    await _town(tester);
    expect(find.textContaining('NEL'), findsOneWidget);
    expect(find.text('Flash Flood Alert'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Find stops near me'),
      scrollStep,
    );
    await tap(tester, find.text('Find stops near me'));
    await until(tester, find.text('0 m walk'));
    expect(find.text('Town Stop 1'), findsWidgets);
  });
}

void _stopFeatures() {
  testWidgets('[STOP-3] [STOP-2] times, route and service status', (
    tester,
  ) async {
    await _town(tester);
    await _openStop(tester, townStops.last);
    await until(tester, find.textContaining('First bus'));
    expect(find.textContaining('Last bus'), findsWidgets);
    expect(find.textContaining('Every 7-9 min'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Not in operation'),
      scrollStep,
    );
    expect(find.text('Not in operation'), findsOneWidget);
    await back(tester);
    await back(tester);
    await _search(tester, '1');
    await tap(tester, find.widgetWithIcon(ListTile, Icons.route));
    expect(find.text('Town Stop 1'), findsWidgets);
  });

  testWidgets('[STOP-4] [DATA-2] wheelchair buses and a failing stop', (
    tester,
  ) async {
    final _Town town = await _town(tester);
    await town.model.saveSettings(const AppSettings(wheelchairOnly: true));
    await _openStop(tester, townStops.first);
    await until(tester, find.byType(ArrivalChip));
    expect(find.byIcon(Icons.accessible), findsWidgets);
    final int chips = find.byType(ArrivalChip).evaluate().length;
    expect(find.byIcon(Icons.accessible).evaluate().length, chips);
    await back(tester);
    await back(tester);
    await _openStop(tester, brokenStop);
    await until(tester, find.text('LTA returned an error'));
    final String log = await town.log.read();
    expect(log, contains('server-failure'));
    expect(log, isNot(contains(brokenStop)));
  });

  testWidgets('[DATA-1] an open stop asks at most every 20 seconds', (
    tester,
  ) async {
    final _Town town = await _town(tester);
    await _openStop(tester, townStops.first);
    await until(tester, find.byType(ArrivalChip));
    await tester.pump(_refreshes);
    expect(town.lta.asked, lessThanOrEqualTo(_asksInTime));
  });
}

void _travelFeatures() {
  testWidgets('[MAP-2] [MAP-3] a bus on the map is followed', (tester) async {
    await _town(tester);
    await tap(tester, find.byIcon(Icons.map), settle: false);
    await until(tester, find.text('Choose a bus on the map'));
    // The button does nothing until the map is there, which takes a slow
    // phone a while.
    await untilTrue(tester, () async {
      await tester.tap(find.byTooltip('Centre on my location'));
      await tester.pump(_loads);
      return find.text('Bus 1').evaluate().isNotEmpty;
    });
    await tap(tester, find.text('Follow'), settle: false);
    await until(tester, find.text('Stop following'));
    await tester.pump(_refreshes);
    expect(tester.takeException(), isNull);
  });

  testWidgets('[TRIP-1] [TRIP-2] [SEARCH-1] a trip with a ride alert', (
    tester,
  ) async {
    await _town(tester);
    await _search(tester, 'Mall');
    await until(tester, find.text('Town Mall'));
    await back(tester);
    await tap(tester, find.byIcon(Icons.alt_route));
    await tap(tester, find.text('Choose a destination').first);
    await until(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), townStops.last);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Town Stop 6'));
    await until(tester, find.textContaining('Direct'));
    await tap(tester, find.textContaining('Direct'));
    await tap(tester, find.text('Start ride alert'));
    await until(tester, find.text('Alert set'));
    expect(find.text('Alert set'), findsOneWidget);
  });
}

void _alertFeatures() {
  testWidgets('[ALERT-2] [ALERT-3] leave and last bus alerts', (tester) async {
    await _town(tester);
    await _openStop(tester, townStops.first);
    await _alert(tester, 'Alert when to leave');
    await tester.pumpAndSettle();
    await _alert(tester, 'Remind before the last bus');
    expect(find.text('Alert set'), findsWidgets);
  });

  testWidgets('[EXTRA-1] [EXTRA-2] [EXTRA-3] widget, shortcuts and backup', (
    tester,
  ) async {
    final _Town town = await _town(tester, saved: [Favourite(townStops[1])]);
    final DeviceServices phone = town.model.services.device;
    await phone.home.setShortcuts({townStops[1]: 'Town Stop 2'});
    // The widget is filled by the alert service, which runs without a screen.
    // It starts this function of main.dart, which has to be in the test app.
    expect(alertMain, isNotNull);
    expect(
      await phone.alerts.start(const WidgetRequest('83139').encode()),
      isTrue,
    );
    await untilTrue(tester, () async => await phone.alerts.active() == null);
    final String backup = town.model.backupText();
    await town.model.removeFavourite(townStops[1]);
    expect(await town.model.restore(backup), isTrue);
    expect(town.model.favourites.entries.single.stopCode, townStops[1]);
  });
}

/// Every feature of the requirements that the demo run leaves out.
void featureTests() {
  _homeFeatures();
  _stopFeatures();
  _travelFeatures();
  _alertFeatures();
}
