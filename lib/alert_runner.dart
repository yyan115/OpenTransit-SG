import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import 'composition.dart';
import 'domain/alert_request.dart';
import 'domain/alert_session.dart';
import 'domain/alerts.dart';
import 'domain/arrival.dart';
import 'domain/countdown.dart';
import 'domain/transit.dart';
import 'l10n/app_localizations.dart';
import 'ui/format.dart';
import 'ui/services.dart';

/// Channel between the alert service and Dart.
const MethodChannel alertChannel = MethodChannel('opentransit/alerts');
const int _widgetLines = 8;

/// Runs one alert without a screen and tells Android when it has ended.
Future<void> runAlert(List<String> arguments, [AppServices? given]) async {
  assert(arguments.length <= 1, 'one request at most');
  assert(alertChannel.name.isNotEmpty, 'a channel');
  final WidgetsBinding _ = WidgetsFlutterBinding.ensureInitialized();
  final AlertRequest? request = arguments.isEmpty
      ? null
      : AlertRequest.decode(arguments.first);
  if (request != null) {
    final AppServices services =
        given ?? await buildServices(withMap: false, channel: alertChannel);
    final runner = AlertRunner(
      services,
      lookupAppLocalizations(const Locale('en')),
    );
    // The service waits for the end of the alert, also of one that failed.
    try {
      await runner.run(request);
    } finally {
      await alertChannel.invokeMethod<void>('done');
    }
  } else {
    await alertChannel.invokeMethod<void>('done');
  }
}

/// Turns alert events into notifications.
class AlertRunner {
  /// Creates an [AlertRunner].
  const new(this.services, this.text, {this.wait = pause});

  /// The services of the app.
  final AppServices services;

  /// Texts of the app.
  final AppLocalizations text;

  /// Waits between checks.
  final Pause wait;

  /// Runs an alert until it ends.
  Future<void> run(AlertRequest request) async {
    assert(request.toJson().isNotEmpty, 'a request');
    assert(text.localeName.isNotEmpty, 'texts are loaded');
    final TransitNetwork network = await services.data.network.network();
    final watch = BusWatch(
      services.data.arrivals,
      clock: services.info.clock,
      wait: wait,
    );
    String name(String code) => network.stops[code]?.name ?? code;
    switch (request) {
      case ArrivalRequest():
        await _bus(
          watch.near(request),
          request.service,
          name(request.stopCode),
        );
      case LeaveRequest():
        await _bus(
          watch.leave(request),
          request.service,
          name(request.stopCode),
        );
      case RideRequest():
        await _ride(request, network);
      case WidgetRequest():
        await _widget(request.stopCode, name(request.stopCode));
    }
  }

  Future<void> _bus(
    Stream<BusEvent> events,
    String service,
    String stop,
  ) async {
    assert(service.isNotEmpty, 'a service');
    assert(stop.isNotEmpty, 'a stop name');
    await for (final event in events) {
      switch (event) {
        case Watching(:final next):
          await _status(
            text.watchingTitle(service),
            next == null ? stop : '$stop · ${_wait(next)}',
            next?.timing.eta,
          );
        case BusNear(:final arrival):
          await _notify(
            text.notifyArrivingTitle(service),
            text.notifyArrivingText(_minutes(arrival), stop),
          );
        case LeaveNow(:final arrival):
          await _notify(
            text.notifyLeaveTitle,
            text.notifyLeaveText(service, stop, _minutes(arrival)),
          );
        case BusGaveUp():
          await _notify(text.watchingTitle(service), text.alertExpired);
      }
    }
  }

  Future<void> _ride(RideRequest request, TransitNetwork network) async {
    assert(request.alightIndex > request.boardIndex, 'a ride ahead');
    assert(network.patterns.isNotEmpty, 'a network');
    final ServicePattern? pattern = network
        .patternsOf(request.service)
        .where((p) => p.direction == request.direction)
        .firstOrNull;
    if (pattern == null || request.alightIndex >= pattern.stops.length) {
      return;
    }
    final tracker = RideTracker(
      network,
      pattern,
      request.boardIndex,
      request.alightIndex,
    );
    final String stop =
        network.stops[tracker.alightCode]?.name ?? tracker.alightCode;
    final ride = RideWatch(tracker, services.device.location, wait: wait);
    await for (final RideEvent event in ride.follow()) {
      await _rideEvent(event, request.service, stop);
    }
  }

  Future<void> _rideEvent(RideEvent event, String service, String stop) async {
    assert(stop.isNotEmpty, 'a stop name');
    switch (event) {
      case Riding(:final stopsLeft):
        await _status(
          text.ridingTitle(service),
          '$stop · ${text.stopsLeft(stopsLeft)}',
        );
      case NextStopIsYours():
        await _notify(text.notifyNextStopTitle, stop);
      case Arrived():
        await _notify(text.notifyArrivedTitle, stop);
      case RideGaveUp():
        assert(service.isNotEmpty, 'a service');
    }
  }

  Future<void> _widget(String stopCode, String stop) async {
    assert(stopCode.isNotEmpty, 'a stop code');
    final ArrivalBoard board = await services.data.arrivals.arrivals(stopCode);
    final DateTime now = services.info.clock();
    final String lines = [
      for (final arrival in board.arrivals)
        if (countdown(arrival.timing.eta, now) is! Departed)
          '${arrival.trip.service}  ${_wait(arrival)}',
    ].take(_widgetLines).join('\n');
    await services.device.home.showOnWidget(
      jsonEncode({
        'stop': stopCode,
        'title': stop,
        'lines': lines.isEmpty ? text.noEstimate : lines,
        'updated': DateFormat.Hm().format(now),
      }),
    );
    assert(stop.isNotEmpty, 'a name');
  }

  String _wait(Arrival arrival) => countdownText(
    text,
    countdown(arrival.timing.eta, services.info.clock()),
  );

  int _minutes(Arrival arrival) {
    assert(arrival.trip.service.isNotEmpty, 'a service');
    assert(arrival.timing.eta.year > 0, 'a time');
    final Duration wait = arrival.timing.eta.difference(services.info.clock());
    return math.max(0, wait.inMinutes);
  }

  Future<void> _status(String title, String body, [DateTime? until]) =>
      alertChannel.invokeMethod<void>('status', {
        'title': title,
        'text': body,
        'until': until?.millisecondsSinceEpoch,
      });

  Future<void> _notify(String title, String body) =>
      alertChannel.invokeMethod<void>('notify', {'title': title, 'text': body});
}
