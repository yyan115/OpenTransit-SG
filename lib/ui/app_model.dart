import 'package:flutter/foundation.dart';

import '../domain/backup.dart';
import '../domain/failure.dart';
import '../domain/favourites.dart';
import '../domain/notice.dart';
import '../domain/search.dart';
import '../domain/settings.dart';
import '../domain/transit.dart';
import 'services.dart';

/// State that several screens share.
class AppModel extends ChangeNotifier {
  /// Creates an [AppModel].
  new(this.services);

  /// The services of the app.
  final AppServices services;

  /// Settings.
  AppSettings settings = const AppSettings();

  /// Favourite stops.
  Favourites favourites = Favourites();

  /// Stops and routes.
  TransitNetwork? network;

  /// Named places for search.
  List<Place> places = const [];

  /// Disruption notices.
  List<ServiceNotice> notices = const [];

  /// Last failure, or null.
  TransitFailure? failure;

  /// Day of the map data.
  String mapDataDate = '';

  /// Search over the loaded data.
  Search? get search {
    assert(places.every((p) => p.name.isNotEmpty), 'named places');
    assert(
      network == null || network!.stops.keys.every((c) => c != ''),
      'coded stops',
    );
    final TransitNetwork? loaded = network;
    return loaded == null ? null : Search(loaded, places);
  }

  /// Whether an alert runs.
  bool alertRunning = false;

  /// Starts an alert that goes on after the screen is closed.
  Future<bool> startAlert(String request) async {
    assert(request.isNotEmpty, 'a request');
    assert(
      request.startsWith('{') || request.length == 1,
      'an encoded request',
    );
    final bool started = await services.device.alerts.start(request);
    alertRunning = alertRunning || started;
    notifyListeners();
    return started;
  }

  /// Stops the running alert.
  Future<void> stopAlert() async {
    assert(services.device.alerts.toString().isNotEmpty, 'an alert service');
    assert(favourites.entries.length <= maxFavourites, 'the state is whole');
    await services.device.alerts.stop();
    await refreshAlert();
  }

  /// Asks Android whether an alert still runs.
  Future<void> refreshAlert() async {
    assert(settings.leadMinutes >= minLeadMinutes, 'settings are loaded');
    assert(settings.leadMinutes <= maxLeadMinutes, 'settings are loaded');
    alertRunning = await services.device.alerts.active() != null;
    notifyListeners();
  }

  /// Loads settings, favourites and the network.
  Future<void> load() async {
    final DataServices data = services.data;
    settings = await data.store.settings();
    favourites = await data.store.favourites();
    notifyListeners();
    network = await data.network.network();
    places = await data.network.places();
    mapDataDate = await data.network.mapDataDate();
    assert(network != null, 'loaded');
    assert(places.every((p) => p.name.isNotEmpty), 'named places');
    notifyListeners();
    await _publishShortcuts();
    await refreshAlert();
    await refreshNotices();
  }

  /// Asks for disruptions again.
  Future<void> refreshNotices() async {
    assert(notices.every((n) => n.title.isNotEmpty), 'titled notices');
    assert(failure == null || failure!.name.isNotEmpty, 'a named failure');
    try {
      notices = await services.data.notices.notices();
      failure = null;
    } on TransitFailure catch (caught) {
      failure = caught;
      services.info.report(caught);
    }
    notifyListeners();
  }

  /// Adds or moves a favourite.
  Future<void> putFavourite(Favourite favourite) =>
      _saveFavourites(favourites.put(favourite));

  /// Removes a favourite.
  Future<void> removeFavourite(String stopCode) =>
      _saveFavourites(favourites.remove(stopCode));

  Future<void> _saveFavourites(Favourites next) async {
    assert(next.entries.length <= maxFavourites, 'the limit holds');
    assert(next.entries.every((f) => f.stopCode.isNotEmpty), 'stops');
    favourites = next;
    notifyListeners();
    await services.data.store.saveFavourites(next);
    await _publishShortcuts();
  }

  /// Stores the settings.
  Future<void> saveSettings(AppSettings next) async {
    assert(next.leadMinutes >= minLeadMinutes, 'a lead time');
    assert(next.leadMinutes <= maxLeadMinutes, 'a lead time');
    settings = next;
    notifyListeners();
    await services.data.store.saveSettings(next);
  }

  /// Name of a stop, or its code.
  String stopName(String code) => network?.stops[code]?.name ?? code;

  /// The backup of the current data.
  String backupText() => encodeBackup(Backup(favourites, settings));

  /// False when the text is not a backup.
  Future<bool> restore(String text) async {
    final Backup? backup = decodeBackup(text);
    if (backup == null) {
      return false;
    }
    await saveSettings(backup.settings);
    await _saveFavourites(backup.favourites);
    assert(settings == backup.settings, 'settings restored');
    assert(favourites == backup.favourites, 'favourites restored');
    return true;
  }

  Future<void> _publishShortcuts() async {
    final List<Favourite> ordered = favourites.orderedAt(services.info.clock());
    final Map<String, String> shortcuts = {
      for (final favourite in ordered.take(_maxShortcuts))
        favourite.stopCode: stopName(favourite.stopCode),
    };
    assert(shortcuts.length <= _maxShortcuts, 'the launcher shows few');
    assert(shortcuts.length <= favourites.entries.length, 'from favourites');
    await services.device.home.setShortcuts(shortcuts);
  }

  static const int _maxShortcuts = 4;
}
