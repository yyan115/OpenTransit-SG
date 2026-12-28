import '../domain/backup.dart';
import '../domain/favourites.dart';
import '../domain/json.dart';
import '../domain/ports.dart';
import '../domain/settings.dart';

/// File of the favourites.
const String favouritesName = 'favourites.json';

/// File of the settings.
const String settingsName = 'settings.json';

/// Favourites and settings stored as JSON.
class UserData implements UserStore {
  /// Creates an [UserData].
  const new(this._store);

  final DocumentStore _store;

  @override
  Future<Favourites> favourites() async => favouritesFrom(
    tryDecodeJson(await _store.read(favouritesName) ?? '[]'),
  );

  @override
  Future<void> saveFavourites(Favourites favourites) =>
      _store.write(favouritesName, encodeFavourites(favourites));

  @override
  Future<AppSettings> settings() async =>
      settingsFrom(tryDecodeJson(await _store.read(settingsName) ?? '{}'));

  @override
  Future<void> saveSettings(AppSettings settings) =>
      _store.write(settingsName, encodeSettings(settings));
}
