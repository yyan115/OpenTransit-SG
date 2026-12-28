import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/alert_request.dart';
import '../domain/alerts.dart';
import '../domain/geo.dart';
import '../domain/schedule.dart';
import '../domain/transit.dart';
import '../l10n/app_localizations.dart';
import 'app_model.dart';
import 'format.dart';
import 'services.dart';

enum _Alert { near, leave, lastBus }

/// The alerts that can be set for a service at a stop.
class AlertMenu extends StatelessWidget {
  /// Creates an [AlertMenu].
  const new(this.stopCode, this.service, {super.key});

  /// Code of the stop.
  final String stopCode;

  /// Service number.
  final String service;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations text = AppLocalizations.of(context);
    assert(stopCode.isNotEmpty, 'a stop');
    assert(service.isNotEmpty, 'a service');
    return PopupMenuButton<_Alert>(
      icon: const Icon(Icons.add_alert_outlined),
      tooltip: text.alertArrival,
      onSelected: (choice) => unawaited(_choose(context, choice)),
      itemBuilder: (context) => [
        PopupMenuItem(value: _Alert.near, child: Text(text.alertArrival)),
        PopupMenuItem(value: _Alert.leave, child: Text(text.alertLeave)),
        PopupMenuItem(value: _Alert.lastBus, child: Text(text.alertLastBus)),
      ],
    );
  }

  Future<void> _choose(BuildContext context, _Alert choice) async {
    assert(context.mounted, 'on screen');
    assert(stopCode.isNotEmpty, 'a stop');
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool done = switch (choice) {
      _Alert.near => await app.startAlert(
        ArrivalRequest(stopCode, service, app.settings.leadMinutes).encode(),
      ),
      _Alert.leave => await _leave(app),
      _Alert.lastBus => await _lastBus(app, text),
    };
    final ScaffoldFeatureController<SnackBar, SnackBarClosedReason> _ =
        messenger.showSnackBar(
          SnackBar(content: Text(done ? text.alertSet : text.alertFailed)),
        );
  }

  /// Needs the position, to know how long the walk takes.
  Future<bool> _leave(AppModel app) async {
    final BusStop? stop = app.network?.stops[stopCode];
    final GeoPoint? here = await app.services.device.location.current();
    if (stop == null || here == null) {
      return false;
    }
    final Duration walk = walkTime(distanceMetres(here, stop.location));
    assert(!walk.isNegative, 'a walking time');
    assert(stop.code == stopCode, 'the stop');
    return await app.startAlert(
      LeaveRequest(stopCode, service, walk.inSeconds).encode(),
    );
  }

  Future<bool> _lastBus(AppModel app, AppLocalizations text) async {
    final ServicePattern pattern = app.network!
        .patternsAt(stopCode)
        .firstWhere((p) => p.service == service);
    final int index = pattern.indexOf(stopCode);
    assert(index != notFound, 'the service stops here');
    final WeekHours? week = pattern.stops[index].hours;
    final DateTime now = app.services.info.clock();
    final DateTime? reminder = lastBusReminder(week, now);
    if (reminder == null) {
      return false;
    }
    final DateTime last = reminder.add(lastBusNotice);
    assert(reminder.isAfter(now), 'in the future');
    assert(last.isAfter(reminder), 'before the last bus');
    await app.services.device.alerts.remind(
      reminder,
      text.notifyLastTitle,
      text.notifyLastText(
        service,
        app.stopName(stopCode),
        clockText(minuteOfDay(last)),
      ),
    );
    return true;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('stopCode', stopCode))
      ..add(StringProperty('service', service));
  }
}
