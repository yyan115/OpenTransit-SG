import 'package:material_ui/material_ui.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/journey.dart';
import 'package:opentransit_sg/domain/notice.dart';
import 'package:opentransit_sg/domain/planner.dart';
import 'package:opentransit_sg/ui/about_screen.dart';
import 'package:opentransit_sg/ui/home_screen.dart';
import 'package:opentransit_sg/ui/journey_screen.dart';
import 'package:opentransit_sg/ui/search_screen.dart';
import 'package:opentransit_sg/ui/service_screen.dart';
import 'package:opentransit_sg/ui/settings_screen.dart';
import 'package:opentransit_sg/ui/stop_screen.dart';
import 'package:opentransit_sg/ui/trips_screen.dart';

import 'app_harness.dart';
import 'sample.dart';

const Duration _soon = Duration(minutes: 3);
const Duration _later = Duration(minutes: 12);
const int _far = 3;

/// A harness with favourites, arrivals and a notice, so screens are full.
Harness filledHarness() {
  final app = Harness(isDemo: true);
  app.store.saved = Favourites([
    const Favourite(stopA),
    const Favourite(stopC, group: FavouriteGroup.morning),
  ]);
  app.arrivals.answer = (stop) => boardOf(stop, [
    arrivalIn(_soon),
    arrivalIn(_later, service: '2', monitored: false),
  ]);
  app.notices.value = [
    const ServiceNotice(NoticeKind.train, 'NEL', 'Delays'),
  ];
  app.location.fixes = [pointAt(0)];
  return app;
}

/// Every screen of the app apart from the map, by its name.
Map<String, Widget> screens() {
  final GeoPoint from = pointAt(0);
  final GeoPoint to = pointAt(_far);
  final Journey journey = JourneyPlanner(sampleNetwork()).plan(from, to).first;
  return {
    'home': const Scaffold(body: HomeScreen()),
    'stop': const StopScreen(stopA),
    'service': const ServiceScreen('1'),
    'search': const SearchScreen(),
    'trips': const Scaffold(body: TripsScreen()),
    'journey': JourneyScreen(journey),
    'settings': const Scaffold(body: SettingsScreen()),
    'about': const AboutScreen(),
  };
}
