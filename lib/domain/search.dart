import 'geo.dart';
import 'transit.dart';

/// Most results shown.
const int searchLimit = 30;

/// A named place that is not a bus stop.
class Place {
  /// Creates a [Place].
  const new(this.name, this.location)
    : assert(name.length > 0, 'name is given');

  /// Name of the place.
  final String name;

  /// Where it is.
  final GeoPoint location;
}

/// One thing that a search found.
sealed class SearchResult {
  /// Creates a [SearchResult].
  const new();
}

/// A found stop.
class StopResult extends SearchResult {
  /// Creates a [StopResult].
  const new(this.stop);

  /// The stop.
  final BusStop stop;
}

/// A found service.
class ServiceResult extends SearchResult {
  /// Creates a [ServiceResult].
  const new(this.service);

  /// Service number.
  final String service;
}

/// A found place.
class PlaceResult extends SearchResult {
  /// Creates a [PlaceResult].
  const new(this.place);

  /// The place.
  final Place place;
}

/// Services first, then stops, then places. A match at the start ranks higher.
class Search {
  /// Creates a [Search].
  new(this.network, [this.places = const []])
    : _services = {for (final p in network.patterns) p.service}.toList()
        ..sort(compareServices);

  /// Stops and services.
  final TransitNetwork network;

  /// Named places for search.
  final List<Place> places;
  final List<String> _services;

  /// Results for a query.
  List<SearchResult> find(String query) {
    final String text = query.trim().toLowerCase();
    if (text.isEmpty) {
      return const [];
    }
    final results = <SearchResult>[
      for (final service in _services)
        if (service.toLowerCase().startsWith(text)) ServiceResult(service),
      for (final stop in _ranked(network.stops.values, text, _stopText))
        StopResult(stop),
      for (final place in _ranked(places, text, (p) => [p.name]))
        PlaceResult(place),
    ];
    final List<SearchResult> limited = results.take(searchLimit).toList();
    assert(limited.length <= searchLimit, 'the limit holds');
    assert(text.isNotEmpty, 'a query');
    return limited;
  }

  static List<String> _stopText(BusStop stop) => [
    stop.code,
    stop.name,
    stop.road,
  ];

  static List<T> _ranked<T>(
    Iterable<T> items,
    String text,
    List<String> Function(T) fields,
  ) {
    final starts = <T>[];
    final contains = <T>[];
    for (final item in items) {
      final List<String> values = [
        for (final f in fields(item)) f.toLowerCase(),
      ];
      if (values.any((v) => v.startsWith(text))) {
        starts.add(item);
      } else if (values.any((v) => v.contains(text))) {
        contains.add(item);
      }
    }
    final result = [...starts, ...contains];
    assert(result.length <= items.length, 'a part of the items');
    assert(starts.length + contains.length == result.length, 'all kept');
    return result;
  }
}
