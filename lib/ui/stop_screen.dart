import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/arrival.dart';
import '../domain/countdown.dart';
import '../domain/failure.dart';
import '../domain/favourites.dart';
import '../domain/schedule.dart';
import '../domain/transit.dart';
import '../l10n/app_localizations.dart';
import 'alert_actions.dart';
import 'app_model.dart';
import 'arrival_chip.dart';
import 'banners.dart';
import 'board_model.dart';
import 'format.dart';
import 'live_board.dart';
import 'service_screen.dart';
import 'services.dart';

const double _spacing = 12;
const int _shown = 3;

/// The arrivals at one stop.
class StopScreen extends StatelessWidget {
  /// Creates a [StopScreen].
  const new(this.stopCode, {super.key});

  /// Code of the stop.
  final String stopCode;

  /// The route to this screen.
  static Route<void> route(String stopCode) =>
      MaterialPageRoute(builder: (_) => StopScreen(stopCode));

  @override
  Widget build(BuildContext context) {
    assert(stopCode.isNotEmpty, 'a stop');
    assert(context.mounted, 'on screen');
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final BusStop? stop = app.network?.stops[stopCode];
    return Scaffold(
      appBar: AppBar(
        title: Text(stop?.name ?? text.stopCode(stopCode)),
        actions: [FavouriteButton(stopCode)],
      ),
      body: LiveBoard(
        stopCode: stopCode,
        builder: (context, model) => RefreshIndicator(
          onRefresh: model.refresh,
          child: _list(context, model, stop),
        ),
      ),
    );
  }

  Widget _list(BuildContext context, BoardModel model, BusStop? stop) {
    assert(model.stopCode == stopCode, 'the model of the stop');
    assert(stop == null || stop.code == stopCode, 'the stop');
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final List<String> services = app.network?.servicesAt(stopCode) ?? const [];
    final TransitFailure? failure = model.failure;
    return ListView(
      children: [
        ListTile(
          title: Text(text.stopCode(stopCode)),
          subtitle: Text(stop?.road ?? ''),
        ),
        if (app.services.info.isDemo)
          InfoBanner(Icons.science_outlined, text.demoBanner),
        if (failure != null)
          InfoBanner(Icons.cloud_off, failureText(text, failure)),
        for (final service in services)
          ServiceRow(stopCode, service, model.board),
      ],
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(StringProperty('stopCode', stopCode));
  }
}

/// Adds a stop to a favourite group or removes it.
class FavouriteButton extends StatelessWidget {
  /// Creates a [FavouriteButton].
  const new(this.stopCode, {super.key});

  /// Code of the stop.
  final String stopCode;

  @override
  Widget build(BuildContext context) {
    assert(context.mounted, 'on screen');
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final FavouriteGroup? group = app.favourites.groupOf(stopCode);
    assert(stopCode.isNotEmpty, 'a stop');
    return PopupMenuButton<_Choice>(
      tooltip: group == null ? text.addFavourite : text.removeFavourite,
      icon: Icon(group == null ? Icons.star_border : Icons.star),
      onSelected: (choice) => unawaited(_apply(app, choice)),
      itemBuilder: (context) => [
        for (final (choice, label) in [
          (_Choice.always, text.groupAlways),
          (_Choice.morning, text.groupMorning),
          (_Choice.evening, text.groupEvening),
        ])
          CheckedPopupMenuItem(
            value: choice,
            checked: choice.group == group,
            child: Text(label),
          ),
        if (group != null)
          PopupMenuItem(
            value: _Choice.remove,
            child: Text(text.removeFavourite),
          ),
      ],
    );
  }

  Future<void> _apply(AppModel app, _Choice choice) {
    final FavouriteGroup? group = choice.group;
    assert(stopCode.isNotEmpty, 'a stop');
    assert(group != null || choice == _Choice.remove, 'a known choice');
    return group == null
        ? app.removeFavourite(stopCode)
        : app.putFavourite(Favourite(stopCode, group: group));
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(StringProperty('stopCode', stopCode));
  }
}

enum _Choice {
  always(FavouriteGroup.always),
  morning(FavouriteGroup.morning),
  evening(FavouriteGroup.evening),
  remove(null);

  new(this.group);

  final FavouriteGroup? group;
}

/// A service at a stop with its next buses and actions.
class ServiceRow extends StatelessWidget {
  /// Creates a [ServiceRow].
  const new(this.stopCode, this.service, this.board, {super.key});

  /// Code of the stop.
  final String stopCode;

  /// Service number.
  final String service;

  /// Latest arrivals, or null.
  final ArrivalBoard? board;

  @override
  Widget build(BuildContext context) {
    final AppModel app = AppScope.of(context);
    final ServicePattern? pattern = app.network
        ?.patternsAt(stopCode)
        .firstWhere(
          (p) => p.service == service,
        );
    assert(service.isNotEmpty, 'a service');
    assert(pattern != null, 'the service stops here');
    final String destination = app.stopName(pattern!.destinationCode);
    final bool wheelchair = app.settings.wheelchairOnly;
    final DateTime now = app.services.info.clock();
    final List<(Arrival, Countdown)> coming = [
      for (final arrival in board?.ofService(service) ?? const <Arrival>[])
        if (!wheelchair || arrival.vehicle.wheelchair)
          if (countdown(arrival.timing.eta, now) case final value
              when value is! Departed)
            (arrival, value),
    ];
    return _card(context, pattern, destination, coming);
  }

  Widget _card(
    BuildContext context,
    ServicePattern pattern,
    String destination,
    List<(Arrival, Countdown)> coming,
  ) {
    assert(pattern.service == service, 'the service');
    assert(destination.isNotEmpty, 'a destination');
    final AppLocalizations text = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: () => Navigator.of(context).push(ServiceScreen.route(service)),
        child: Padding(
          padding: const EdgeInsets.all(_spacing),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(service, style: theme.textTheme.headlineSmall),
                  const SizedBox(width: _spacing),
                  Expanded(child: Text(text.towards(destination))),
                  AlertMenu(stopCode, service),
                ],
              ),
              _times(context, coming),
              Text(_facts(context, pattern), style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }

  Widget _times(BuildContext context, List<(Arrival, Countdown)> coming) {
    assert(coming.every((c) => c.$1.trip.service == service), 'one service');
    assert(context.mounted, 'on screen');
    final AppLocalizations text = AppLocalizations.of(context);
    if (coming.isEmpty) {
      return Text(_advice(context, text));
    }
    return Wrap(
      spacing: _spacing,
      children: [
        for (final (arrival, value) in coming.take(_shown))
          ArrivalChip(arrival, value),
      ],
    );
  }

  /// The message that LTA asks for when no time is known.
  String _advice(BuildContext context, AppLocalizations text) {
    assert(context.mounted, 'on screen');
    assert(stopCode.isNotEmpty, 'a stop');
    final AppModel app = AppScope.of(context);
    final ServiceStatus status = serviceStatus(
      _hours(context),
      app.services.info.clock(),
    );
    return status == ServiceStatus.notOperating
        ? text.notInOperation
        : text.noEstimate;
  }

  WeekHours? _hours(BuildContext context) {
    assert(context.mounted, 'on screen');
    assert(service.isNotEmpty, 'a service');
    final TransitNetwork? network = AppScope.of(context).network;
    final ServicePattern? pattern = network
        ?.patternsAt(stopCode)
        .firstWhere(
          (p) => p.service == service,
        );
    final int index = pattern?.indexOf(stopCode) ?? notFound;
    return index == notFound ? null : pattern!.stops[index].hours;
  }

  String _facts(BuildContext context, ServicePattern pattern) {
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final OperatingHours? hours = _hours(context)
        ?.at(app.services.info.clock());
    final String range =
        app.network?.frequencies[pattern.service]?.at(
          app.services.info.clock(),
        ) ??
        '';
    final List<String> facts = [
      if (hours != null) text.firstBus(clockText(hours.first)),
      if (hours != null) text.lastBus(clockText(hours.last)),
      if (range.isNotEmpty) text.frequency(range),
    ];
    assert(facts.every((fact) => fact.isNotEmpty), 'known facts only');
    assert(pattern.service == service, 'the same service');
    return facts.join(' · ');
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('stopCode', stopCode))
      ..add(StringProperty('service', service))
      ..add(DiagnosticsProperty<ArrivalBoard?>('board', board));
  }
}
