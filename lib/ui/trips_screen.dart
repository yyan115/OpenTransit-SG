import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/geo.dart';
import '../domain/journey.dart';
import '../domain/planner.dart';
import '../domain/search.dart';
import '../domain/transit.dart';
import '../l10n/app_localizations.dart';
import 'app_model.dart';
import 'journey_screen.dart';
import 'search_screen.dart';
import 'services.dart';

const double _spacing = 12;

/// A chosen end of a trip. A null point means the current position.
class TripEnd {
  /// Creates a [TripEnd].
  const new(this.label, [this.point])
    : assert(label.length > 0, 'label is given');

  /// Text shown.
  final String label;

  /// Where on the path.
  final GeoPoint? point;

  /// The state above the context.
  static TripEnd? of(SearchResult result) => switch (result) {
    StopResult(:final stop) => TripEnd(stop.name, stop.location),
    PlaceResult(:final place) => TripEnd(place.name, place.location),
    ServiceResult() => null,
  };
}

/// Plans a trip between two ends.
class TripsScreen extends StatefulWidget {
  /// Creates a [TripsScreen].
  const new({super.key});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  TripEnd? _from;
  TripEnd? _to;
  List<Journey>? _journeys;
  var _noLocation = false;

  @override
  Widget build(BuildContext context) {
    assert(_journeys == null || _to != null, 'results need a destination');
    assert(context.mounted, 'on screen');
    final AppLocalizations text = AppLocalizations.of(context);
    final List<Journey>? journeys = _journeys;
    return Scaffold(
      appBar: AppBar(title: Text(text.trips)),
      body: ListView(
        padding: const EdgeInsets.all(_spacing),
        children: [
          _field(
            context,
            text.from,
            _from?.label ?? text.myLocation,
            isStart: true,
          ),
          _field(
            context,
            text.to,
            _to?.label ?? text.chooseDestination,
            isStart: false,
          ),
          if (_noLocation) ListTile(title: Text(text.locationUnavailable)),
          if (journeys != null && journeys.isEmpty)
            ListTile(title: Text(text.noJourneys)),
          for (final journey in journeys ?? const <Journey>[])
            JourneyCard(journey),
        ],
      ),
    );
  }

  Widget _field(
    BuildContext context,
    String label,
    String value, {
    required bool isStart,
  }) {
    assert(label.isNotEmpty, 'a label');
    assert(value.isNotEmpty, 'a value');
    return ListTile(
      leading: Icon(isStart ? Icons.trip_origin : Icons.place),
      title: Text(value),
      subtitle: Text(label),
      onTap: () => unawaited(_pick(context, isStart: isStart)),
    );
  }

  Future<void> _pick(BuildContext context, {required bool isStart}) async {
    assert(context.mounted, 'on screen');
    assert(mounted, 'the state is alive');
    final SearchResult? result = await Navigator.of(context)
        .push(SearchScreen.picker());
    if (result == null || !mounted) {
      return;
    }
    final TripEnd? end = TripEnd.of(result);
    setState(() {
      if (isStart) {
        _from = end;
      } else {
        _to = end;
      }
    });
    await _plan();
  }

  Future<void> _plan() async {
    final AppModel app = AppScope.of(context);
    final GeoPoint? to = _to?.point;
    final TransitNetwork? network = app.network;
    if (to == null || network == null) {
      return;
    }
    final GeoPoint? from =
        _from?.point ?? await app.services.device.location.current();
    if (!mounted) {
      return;
    }
    setState(() {
      _noLocation = from == null;
      _journeys = from == null ? null : JourneyPlanner(network).plan(from, to);
    });
    assert(_journeys == null || !_noLocation, 'results need a start');
    assert((_journeys?.length ?? 0) <= journeyLimit, 'a short list');
  }
}

/// One way to make a trip.
class JourneyCard extends StatelessWidget {
  /// Creates a [JourneyCard].
  const new(this.journey, {super.key});

  /// The trip.
  final Journey journey;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations text = AppLocalizations.of(context);
    final int? minutes = journey.timetableMinutes;
    final List<String> facts = [
      if (journey.transfers == 0) text.direct else text.oneChange,
      text.journeyStops(journey.stopCount),
      text.walkMetres(journey.walkMetres.round()),
      if (minutes != null) text.journeyMinutes(minutes),
    ];
    assert(journey.legs.isNotEmpty, 'a journey');
    assert(facts.isNotEmpty, 'facts');
    return Card(
      child: ListTile(
        title: Text(journey.legs.map((leg) => leg.service).join(' → ')),
        subtitle: Text(facts.join(' · ')),
        onTap: () => Navigator.of(context).push(JourneyScreen.route(journey)),
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<Journey>('journey', journey));
  }
}
