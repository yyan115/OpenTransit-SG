import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/arrival.dart';
import '../domain/countdown.dart';
import '../domain/failure.dart';
import '../domain/favourites.dart';
import '../domain/geo.dart';
import '../domain/transit.dart';
import '../l10n/app_localizations.dart';
import 'app_model.dart';
import 'banners.dart';
import 'format.dart';
import 'live_board.dart';
import 'search_screen.dart';
import 'services.dart';
import 'stop_screen.dart';

const int _nearbyStops = 8;
const int _previewServices = 6;
const double _spacing = 12;

/// Favourite and nearby stops.
class HomeScreen extends StatefulWidget {
  /// Creates a [HomeScreen].
  const new({this.active = true, super.key});

  /// Whether the screen is shown.
  final bool active;

  @override
  State<HomeScreen> createState() => _HomeScreenState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<bool>('active', active));
  }
}

class _HomeScreenState extends State<HomeScreen> {
  List<(BusStop, double)>? _nearby;
  var _locating = false;
  var _noLocation = false;

  @override
  Widget build(BuildContext context) {
    assert(_nearby == null || _nearby!.length <= _nearbyStops, 'a few stops');
    assert(!_locating || !_noLocation || _noLocation, 'a state');
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(text.appName),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: text.search,
            onPressed: () => Navigator.of(context).push(SearchScreen.route()),
          ),
        ],
      ),
      body: app.network == null
          ? const Center(child: CircularProgressIndicator())
          : _content(context),
    );
  }

  Widget _content(BuildContext context) {
    assert(context.mounted, 'on screen');
    assert(AppScope.of(context).network != null, 'loaded');
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final List<Favourite> ordered = app.favourites.orderedAt(
      app.services.info.clock(),
    );
    return RefreshIndicator(
      onRefresh: app.refreshNotices,
      child: ListView(
        children: [
          ...statusBanners(
            text,
            app.services.data.network.origin,
            app.notices,
            isDemo: app.services.info.isDemo,
          ),
          if (app.alertRunning) _running(context),
          _heading(context, text.favourites),
          if (ordered.isEmpty) ListTile(title: Text(text.noFavourites)),
          for (final favourite in ordered)
            StopCard(favourite.stopCode, active: widget.active),
          _heading(context, text.nearby),
          ..._nearbySection(context),
        ],
      ),
    );
  }

  Widget _running(BuildContext context) {
    assert(context.mounted, 'on screen');
    assert(AppScope.of(context).alertRunning, 'an alert runs');
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    return ListTile(
      leading: const Icon(Icons.notifications_active_outlined),
      title: Text(text.alertActive),
      trailing: TextButton(
        onPressed: () => unawaited(app.stopAlert()),
        child: Text(text.alertStop),
      ),
    );
  }

  Widget _heading(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.all(_spacing),
    child: Semantics(
      header: true,
      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    ),
  );

  List<Widget> _nearbySection(BuildContext context) {
    assert(context.mounted, 'on screen');
    assert(_nearby == null || !_noLocation, 'stops or a reason');
    final AppLocalizations text = AppLocalizations.of(context);
    final List<(BusStop, double)>? nearby = _nearby;
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: _spacing),
        child: FilledButton.icon(
          onPressed: _locating ? null : () => unawaited(_locate()),
          icon: const Icon(Icons.my_location),
          label: Text(text.findNearby),
        ),
      ),
      if (_noLocation) ListTile(title: Text(text.locationUnavailable)),
      for (final (stop, metres) in nearby ?? const <(BusStop, double)>[])
        ListTile(
          title: Text(stop.name),
          subtitle: Text(stop.road),
          trailing: Text(text.walkMetres(metres.round())),
          onTap: () => Navigator.of(context).push(StopScreen.route(stop.code)),
        ),
    ];
  }

  Future<void> _locate() async {
    final AppModel app = AppScope.of(context);
    setState(() => _locating = true);
    final GeoPoint? here = await app.services.device.location.current();
    if (!mounted) {
      return;
    }
    final TransitNetwork? network = app.network;
    setState(() {
      _locating = false;
      _noLocation = here == null;
      _nearby = here == null || network == null
          ? null
          : [
              for (final stop in network.stopsNear(here, limit: _nearbyStops))
                (stop, distanceMetres(here, stop.location)),
            ];
    });
    assert(!_locating, 'done');
    assert(_nearby == null || _nearby!.length <= _nearbyStops, 'a few');
  }
}

/// A favourite stop with the next bus of its services.
class StopCard extends StatelessWidget {
  /// Creates a [StopCard].
  const new(this.stopCode, {this.active = true, super.key});

  /// Code of the stop.
  final String stopCode;

  /// Whether the screen is shown.
  final bool active;

  @override
  Widget build(BuildContext context) {
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    assert(stopCode.isNotEmpty, 'a stop');
    return Card(
      child: LiveBoard(
        stopCode: stopCode,
        active: active,
        builder: (context, model) {
          final TransitFailure? failure = model.failure;
          return ListTile(
            title: Text(app.stopName(stopCode)),
            subtitle: failure != null && model.board == null
                ? Text(failureText(text, failure))
                : Text(_next(context, model.board)),
            onTap: () => Navigator.of(context).push(StopScreen.route(stopCode)),
          );
        },
      ),
    );
  }

  /// Each service with its next time, such as "190 3 min".
  String _next(BuildContext context, ArrivalBoard? board) {
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    if (board == null) {
      return text.stopCode(stopCode);
    }
    assert(board.stopCode == stopCode, 'the board of the stop');
    final DateTime now = app.services.info.clock();
    final first = <String, String>{};
    for (final Arrival arrival in board.arrivals) {
      final Countdown value = countdown(arrival.timing.eta, now);
      if (value is Departed) {
        continue;
      }
      final String _ = first.putIfAbsent(
        arrival.trip.service,
        () => countdownText(text, value),
      );
    }
    final List<String> services = first.keys.toList()..sort(compareServices);
    assert(services.length == first.length, 'every service once');
    assert(services.length <= board.arrivals.length, 'from the board');
    if (services.isEmpty) {
      return text.noEstimate;
    }
    return [
      for (final service in services.take(_previewServices))
        '$service  ${first[service]}',
    ].join('   ');
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('stopCode', stopCode))
      ..add(DiagnosticsProperty<bool>('active', active));
  }
}
