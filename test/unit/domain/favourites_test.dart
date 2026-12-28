import 'package:opentransit_sg/domain/backup.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/json.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:test/test.dart';

import '../../support/sample.dart';

const int _morningHour = 8;
const int _eveningHour = 18;
const int _extra = 5;
const int _tooLong = 31;
const int _lead = 10;
const int _deep = 40;

Favourites _three() => Favourites()
    .put(const Favourite(stopA, group: FavouriteGroup.evening))
    .put(const Favourite(stopB))
    .put(const Favourite(stopC, group: FavouriteGroup.morning));

DateTime _at(int hour) => DateTime(year, december, mondayDay, hour);

List<String> _codes(List<Favourite> list) => [for (final f in list) f.stopCode];

void main() {
  test('[HOME-2] favourites of the time of day come first', () {
    final Favourites all = _three();
    expect(_codes(all.orderedAt(_at(_morningHour))), [stopC, stopB, stopA]);
    expect(_codes(all.orderedAt(_at(_eveningHour))), [stopA, stopB, stopC]);
    expect(_codes(all.orderedAt(_at(noon))), [stopB, stopA, stopC]);
  });

  test('[HOME-1] favourites are added, moved and removed', () {
    final Favourites all = _three().put(
      const Favourite(stopA, group: FavouriteGroup.morning),
    );
    expect(all.entries, hasLength(_three().entries.length));
    expect(all.groupOf(stopA), FavouriteGroup.morning);
    expect(all.groupOf(stopF), isNull);
    expect(all.groupOf(stopB), isNotNull);
    expect(all.remove(stopB).groupOf(stopB), isNull);
  });

  test('[HOME-1] a full list takes no more', () {
    var full = Favourites();
    for (var i = 0; i < maxFavourites + _extra; i++) {
      full = full.put(Favourite('$i'));
    }
    expect(full.entries, hasLength(maxFavourites));
  });

  test('[EXTRA-3] a backup round trips', () {
    final backup = Backup(
      _three(),
      const AppSettings(
        theme: ThemeChoice.dark,
        leadMinutes: _lead,
        wheelchairOnly: true,
      ),
    );
    final Backup? read = decodeBackup(encodeBackup(backup));
    expect(read, isNotNull);
    expect(_codes(read!.favourites.entries), _codes(backup.favourites.entries));
    expect(read.settings.theme, ThemeChoice.dark);
    expect(read.settings.leadMinutes, _lead);
    expect(read.settings.wheelchairOnly, isTrue);
    expect(encodeSettings(read.settings), contains('dark'));
    expect(encodeFavourites(read.favourites), contains(stopA));
  });

  test('[EXTRA-3] foreign or broken backups are refused', () {
    expect(decodeBackup('{"version":99}'), isNull);
    expect(decodeBackup('[1]'), isNull);
    expect(decodeBackup('{'), isNull);
    expect(decodeBackup(' ' * (maxBackupLength + 1)), isNull);
  });

  test('[EXTRA-3] broken values fall back to defaults', () {
    final AppSettings read = settingsFrom({
      'theme': 'pink',
      'leadMinutes': _tooLong,
    });
    expect(read.theme, ThemeChoice.system);
    expect(read.leadMinutes, maxLeadMinutes);
    expect(settingsFrom({'leadMinutes': 'x'}).leadMinutes, defaultLeadMinutes);
    expect(settingsFrom(null).theme, ThemeChoice.system);
    expect(favouritesFrom('x').entries, isEmpty);
    final Favourites kept = favouritesFrom([
      1,
      {'stop': ''},
      {'stop': 1},
      {'stop': stopA, 'group': 'noon'},
    ]);
    expect(kept.groupOf(stopA), FavouriteGroup.always);
    expect(kept.entries, hasLength(1));
  });

  test('[EXTRA-3] settings copy with changes', () {
    const start = AppSettings();
    expect(start.copyWith().theme, start.theme);
    expect(start.copyWith(theme: ThemeChoice.light).theme, ThemeChoice.light);
    expect(start.copyWith(leadMinutes: _lead).leadMinutes, _lead);
    expect(start.copyWith(wheelchairOnly: true).wheelchairOnly, isTrue);
  });

  test('[DATA-2] deeply nested text is refused before parsing', () {
    expect(tryDecodeJson('[' * _deep + ']' * _deep), isNull);
    expect(tryDecodeJson(r'{"a":"[[[\"]]]"}'), isNotNull);
    expect(tryDecodeJson('{"a":}'), isNull);
  });
}
