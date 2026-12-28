import 'dart:convert';

import 'favourites.dart';
import 'json.dart';
import 'settings.dart';

/// Version of the backup format.
const int backupVersion = 1;

/// Longest backup text.
const int maxBackupLength = 100000;

/// Favourites and settings for a backup file.
class Backup {
  /// Creates a [Backup].
  const new(this.favourites, this.settings);

  /// Favourite stops.
  final Favourites favourites;

  /// Settings.
  final AppSettings settings;
}

/// Settings as text.
String encodeSettings(AppSettings settings) =>
    jsonEncode(_settingsMap(settings));

Map<String, Object> _settingsMap(AppSettings s) => {
  'theme': s.theme.name,
  'leadMinutes': s.leadMinutes,
  'wheelchairOnly': s.wheelchairOnly,
};

/// Favourites as text.
String encodeFavourites(Favourites favourites) =>
    jsonEncode(_favouriteList(favourites));

List<Map<String, String>> _favouriteList(Favourites favourites) => [
  for (final f in favourites.entries)
    {'stop': f.stopCode, 'group': f.group.name},
];

/// A backup file.
String encodeBackup(Backup backup) => jsonEncode({
  'version': backupVersion,
  'favourites': _favouriteList(backup.favourites),
  'settings': _settingsMap(backup.settings),
});

/// Unknown or broken values fall back to the defaults.
AppSettings settingsFrom(Object? json) {
  if (json is! Map<String, Object?>) {
    return const AppSettings();
  }
  final Object? lead = json['leadMinutes'];
  final result = AppSettings(
    theme: _named(ThemeChoice.values, json['theme']) ?? ThemeChoice.system,
    leadMinutes: lead is int
        ? lead.clamp(minLeadMinutes, maxLeadMinutes)
        : defaultLeadMinutes,
    wheelchairOnly: json['wheelchairOnly'] == true,
  );
  assert(result.leadMinutes >= minLeadMinutes, 'clamped');
  assert(result.leadMinutes <= maxLeadMinutes, 'clamped');
  return result;
}

/// Reads stored favourites.
Favourites favouritesFrom(Object? json) {
  var result = Favourites();
  if (json is! List<Object?>) {
    return result;
  }
  for (final Object? item in json.take(maxFavourites)) {
    if (item is! Map<String, Object?>) {
      continue;
    }
    final Object? stop = item['stop'];
    if (stop is! String || stop.isEmpty) {
      continue;
    }
    final FavouriteGroup? group = _named(FavouriteGroup.values, item['group']);
    result = result.put(
      Favourite(stop, group: group ?? FavouriteGroup.always),
    );
  }
  assert(result.entries.length <= maxFavourites, 'the limit holds');
  assert(result.entries.every((f) => f.stopCode.isNotEmpty), 'valid stops');
  return result;
}

T? _named<T extends Enum>(List<T> values, Object? name) {
  assert(values.isNotEmpty, 'something to name');
  assert(
    values.map((v) => v.name).toSet().length == values.length,
    'names are unique',
  );
  for (final value in values) {
    if (value.name == name) {
      return value;
    }
  }
  return null;
}

/// Null when the text is not a backup this version can read.
Backup? decodeBackup(String text) {
  if (text.length > maxBackupLength) {
    return null;
  }
  final Object? json = tryDecodeJson(text);
  if (json is! Map<String, Object?> || json['version'] != backupVersion) {
    return null;
  }
  final backup = Backup(
    favouritesFrom(json['favourites']),
    settingsFrom(json['settings']),
  );
  assert(backup.favourites.entries.length <= maxFavourites, 'the limit');
  assert(backup.settings.leadMinutes >= minLeadMinutes, 'valid settings');
  return backup;
}
