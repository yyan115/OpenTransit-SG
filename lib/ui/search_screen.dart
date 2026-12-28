import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/search.dart';
import '../domain/transit.dart';
import '../l10n/app_localizations.dart';
import 'service_screen.dart';
import 'services.dart';
import 'stop_screen.dart';

/// Finds stops, services and places. With [pick] it returns the choice.
class SearchScreen extends StatefulWidget {
  /// Creates a [SearchScreen].
  const new({this.pick = false, super.key});

  /// Whether the screen returns a choice.
  final bool pick;

  /// The route to this screen.
  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const SearchScreen());

  /// The search as a chooser.
  static Route<SearchResult> picker() =>
      MaterialPageRoute(builder: (_) => const SearchScreen(pick: true));

  @override
  State<SearchScreen> createState() => _SearchScreenState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<bool>('pick', pick));
  }
}

class _SearchScreenState extends State<SearchScreen> {
  var _results = const <SearchResult>[];
  var _query = '';

  @override
  Widget build(BuildContext context) {
    assert(_results.length <= searchLimit, 'a short list');
    assert(_query == _query.trim(), 'a trimmed query');
    final AppLocalizations text = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          decoration: InputDecoration(
            hintText: text.searchHint,
            border: InputBorder.none,
          ),
          onChanged: _find,
        ),
      ),
      body: _results.isEmpty && _query.isNotEmpty
          ? ListTile(title: Text(text.noResults))
          : ListView.builder(
              itemCount: _results.length,
              itemBuilder: (context, index) => _tile(context, _results[index]),
            ),
    );
  }

  void _find(String query) {
    final Search? search = AppScope.of(context).search;
    setState(() {
      _query = query.trim();
      _results = widget.pick
          ? [
              for (final r in search?.find(query) ?? const <SearchResult>[])
                if (r is! ServiceResult) r,
            ]
          : search?.find(query) ?? const [];
    });
    assert(_results.length <= searchLimit, 'a short list');
    assert(
      !widget.pick || _results.every((r) => r is! ServiceResult),
      'places',
    );
  }

  Widget _tile(BuildContext context, SearchResult result) {
    final (IconData, String, String) parts = _describe(result);
    final IconData icon = parts.$1;
    final String title = parts.$2;
    final String subtitle = parts.$3;
    assert(title.isNotEmpty, 'a title');
    assert(!widget.pick || result is! ServiceResult, 'no services to pick');
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      onTap: () => _open(context, result),
    );
  }

  static (IconData, String, String) _describe(SearchResult result) =>
      switch (result) {
        StopResult(:final stop) => (
          Icons.directions_bus,
          stop.name,
          '${stop.code}  ${stop.road}',
        ),
        ServiceResult(:final service) => (Icons.route, service, ''),
        PlaceResult(:final place) => (Icons.place, place.name, ''),
      };

  void _open(BuildContext context, SearchResult result) {
    assert(context.mounted, 'on screen');
    assert(!widget.pick || result is! ServiceResult, 'no services to pick');
    final NavigatorState navigator = Navigator.of(context);
    if (widget.pick) {
      return navigator.pop(result);
    }
    final Route<void>? route = switch (result) {
      StopResult(:final stop) => StopScreen.route(stop.code),
      ServiceResult(:final service) => ServiceScreen.route(service),
      PlaceResult(:final place) => _nearPlace(context, place),
    };
    if (route != null) {
      navigator.push(route);
    }
  }

  /// A place opens the stop closest to it.
  Route<void>? _nearPlace(BuildContext context, Place place) {
    assert(place.name.isNotEmpty, 'a named place');
    assert(context.mounted, 'on screen');
    final TransitNetwork? network = AppScope.of(context).network;
    final List<BusStop>? nearest = network?.stopsNear(place.location, limit: 1);
    if (nearest == null || nearest.isEmpty) {
      return null;
    }
    return StopScreen.route(nearest.first.code);
  }
}
