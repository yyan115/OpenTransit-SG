import 'arrival.dart';
import 'favourites.dart';
import 'geo.dart';
import 'notice.dart';
import 'search.dart';
import 'settings.dart';
import 'transit.dart';

/// Gives the current time.
typedef Clock = DateTime Function();

/// Where arrivals come from.
abstract interface class ArrivalSource {
  /// The arrivals at a stop.
  Future<ArrivalBoard> arrivals(String stopCode);
}

/// Where the stops and routes on screen come from.
enum NetworkOrigin {
  /// Downloaded from LTA in this session.
  lta,

  /// Downloaded from LTA before.
  savedLta,

  /// Taken from OpenStreetMap when the app was built.
  bundled,
}

/// Where stops, routes and places come from.
abstract interface class NetworkSource {
  /// Stops and routes.
  Future<TransitNetwork> network();

  /// Named places.
  Future<List<Place>> places();

  /// Where the network came from.
  NetworkOrigin get origin;

  /// The day the bundled map data was taken.
  Future<String> mapDataDate();
}

/// Where disruption notices come from.
abstract interface class NoticeSource {
  /// Current disruptions.
  Future<List<ServiceNotice>> notices();
}

/// Favourites and settings.
abstract interface class UserStore {
  /// The stored favourites.
  Future<Favourites> favourites();

  /// Stores the favourites.
  Future<void> saveFavourites(Favourites favourites);

  /// The stored settings.
  Future<AppSettings> settings();

  /// Stores the settings.
  Future<void> saveSettings(AppSettings settings);
}

/// Small documents kept on the phone, such as favourites.
abstract interface class DocumentStore {
  /// The stored text, or null without one.
  Future<String?> read(String name);

  /// Stores a text.
  Future<void> write(String name, String content);
}

/// The position of the phone.
abstract interface class LocationPort {
  /// Null without permission or without a fix.
  Future<GeoPoint?> current();
}

/// Alerts that keep running after the screen is closed.
abstract interface class AlertPort {
  /// Starts an alert.
  Future<bool> start(String request);

  /// Stops the running alert.
  Future<void> stop();

  /// The running alert, or null.
  Future<String?> active();

  /// Reminds once at [time] without keeping the app running.
  Future<void> remind(DateTime time, String title, String text);
}

/// The widget and shortcuts.
abstract interface class HomeScreenPort {
  /// Updates the widget.
  Future<void> showOnWidget(String content);

  /// Stops offered on the app icon.
  Future<void> setShortcuts(Map<String, String> stops);
}

/// Files that the user picks.
abstract interface class FilePort {
  /// Saves a text to a file that the user picks.
  Future<bool> save(String name, String content);

  /// The text of a file that the user picks.
  Future<String?> open();
}
