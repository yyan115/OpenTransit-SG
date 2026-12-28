import 'package:opentransit_sg/data/user_data.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';
import '../support/sample.dart';

Map<String, UserStore> _stores() => {
  'UserData': UserData(MemoryStore()),
  'FakeUserStore': FakeUserStore(),
};

void main() {
  for (final MapEntry<String, UserStore> entry in _stores().entries) {
    test('[EXTRA-3] ${entry.key} gives back what it took', () async {
      await entry.value.saveFavourites(
        Favourites([const Favourite(stopB)]),
      );
      await entry.value.saveSettings(
        const AppSettings(theme: ThemeChoice.light),
      );
      expect((await entry.value.favourites()).groupOf(stopB), isNotNull);
      expect((await entry.value.settings()).theme, ThemeChoice.light);
    });
  }
}
