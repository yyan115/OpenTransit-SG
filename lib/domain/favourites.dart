/// When a favourite comes first on the home screen.
enum FavouriteGroup {
  /// Shown in the same place all day.
  always,

  /// Shown first before noon.
  morning,

  /// Shown first from the late afternoon.
  evening,
}

/// Morning stops at this hour.
const int morningEndsAtHour = 12;

/// Evening starts at this hour.
const int eveningStartsAtHour = 16;

/// Most favourites kept.
const int maxFavourites = 100;

/// A favourite stop and its group.
class Favourite {
  /// Creates a [Favourite].
  const new(this.stopCode, {this.group = FavouriteGroup.always})
    : assert(stopCode.length > 0, 'stopCode is given');

  /// Code of the stop.
  final String stopCode;

  /// When the stop comes first.
  final FavouriteGroup group;
}

/// Favourite stops in the order the user added them.
class Favourites {
  /// Creates a [Favourites].
  new([List<Favourite> entries = const []])
    : assert(entries.length <= maxFavourites, 'entries.length is in range'),
      entries = List.unmodifiable(entries);

  /// The favourites in order.
  final List<Favourite> entries;

  /// The group of a stop, or null.
  FavouriteGroup? groupOf(String stopCode) {
    assert(entries.length <= maxFavourites, 'the limit holds');
    assert(stopCode.isNotEmpty, 'a stop code');
    for (final Favourite entry in entries) {
      if (entry.stopCode == stopCode) {
        return entry.group;
      }
    }
    return null;
  }

  /// Adds the stop or moves it to another group. A full list stays as it is.
  Favourites put(Favourite favourite) {
    final List<Favourite> next = [...entries];
    final int at = next.indexWhere((e) => e.stopCode == favourite.stopCode);
    if (at >= 0) {
      next[at] = favourite;
    } else if (next.length < maxFavourites) {
      next.add(favourite);
    }
    assert(next.length <= maxFavourites, 'the limit holds');
    assert(next.length >= entries.length, 'nothing is lost');
    return Favourites(next);
  }

  /// Without the stop.
  Favourites remove(String stopCode) {
    assert(stopCode.isNotEmpty, 'a stop code');
    final List<Favourite> next = [
      for (final entry in entries)
        if (entry.stopCode != stopCode) entry,
    ];
    assert(next.length <= entries.length, 'only removes');
    return Favourites(next);
  }

  /// Stops of the current time of day first, then all day ones, then the rest.
  List<Favourite> orderedAt(DateTime time) {
    final FavouriteGroup current = groupAt(time);
    int rank(Favourite favourite) {
      assert(favourite.stopCode != '', 'a stop');
      assert(entries.contains(favourite), 'a favourite of the list');
      if (favourite.group == current) {
        return 0;
      }
      return favourite.group == FavouriteGroup.always ? 1 : _otherRank;
    }

    final List<int> indexed = [for (var i = 0; i < entries.length; i++) i]
      ..sort((a, b) {
        final int byRank = rank(entries[a]).compareTo(rank(entries[b]));
        return byRank != 0 ? byRank : a.compareTo(b);
      });
    final List<Favourite> ordered = [for (final i in indexed) entries[i]];
    assert(ordered.length == entries.length, 'the same stops');
    assert(ordered.every(entries.contains), 'only these stops');
    return ordered;
  }

  static const int _otherRank = 2;

  /// The group that leads at a time.
  static FavouriteGroup groupAt(DateTime time) {
    if (time.hour < morningEndsAtHour) {
      return FavouriteGroup.morning;
    }
    if (time.hour >= eveningStartsAtHour) {
      return FavouriteGroup.evening;
    }
    return FavouriteGroup.always;
  }
}
