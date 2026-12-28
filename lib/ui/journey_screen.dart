import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/alert_request.dart';
import '../domain/journey.dart';
import '../l10n/app_localizations.dart';
import 'app_model.dart';
import 'services.dart';
import 'stop_screen.dart';

const double _spacing = 12;

/// The legs of a trip with a ride alert for each.
class JourneyScreen extends StatelessWidget {
  /// Creates a [JourneyScreen].
  const new(this.journey, {super.key});

  /// The trip.
  final Journey journey;

  /// The route to this screen.
  static Route<void> route(Journey journey) =>
      MaterialPageRoute(builder: (_) => JourneyScreen(journey));

  @override
  Widget build(BuildContext context) {
    final AppLocalizations text = AppLocalizations.of(context);
    assert(journey.legs.isNotEmpty, 'a journey');
    assert(journey.transfers < journey.legs.length, 'changes between legs');
    return Scaffold(
      appBar: AppBar(title: Text(text.route)),
      body: ListView(
        padding: const EdgeInsets.all(_spacing),
        children: [for (final leg in journey.legs) _LegCard(leg)],
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<Journey>('journey', journey));
  }
}

class _LegCard extends StatelessWidget {
  /// Creates a [_LegCard].
  const new(this.leg);

  final Leg leg;

  @override
  Widget build(BuildContext context) {
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    assert(leg.stopCount > 0, 'a ride');
    assert(leg.service.isNotEmpty, 'a service');
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: Text(
              leg.service,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            title: Text(text.boardAt(app.stopName(leg.boardCode))),
            subtitle: Text(text.journeyStops(leg.stopCount)),
            onTap: () =>
                Navigator.of(context).push(StopScreen.route(leg.boardCode)),
          ),
          // The button stands under the name, so that large text fits.
          ListTile(title: Text(text.alightAt(app.stopName(leg.alightCode)))),
          Padding(
            padding: const EdgeInsets.all(_spacing),
            child: FilledButton.tonal(
              onPressed: () => unawaited(_startRide(context)),
              child: Text(text.rideStart),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _startRide(BuildContext context) async {
    assert(context.mounted, 'on screen');
    assert(leg.alightIndex > leg.boardIndex, 'a ride');
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool started = await app.startAlert(
      RideRequest(
        leg.service,
        leg.pattern.direction,
        leg.boardIndex,
        leg.alightIndex,
      ).encode(),
    );
    final ScaffoldFeatureController<SnackBar, SnackBarClosedReason> _ =
        messenger.showSnackBar(
          SnackBar(content: Text(started ? text.alertSet : text.alertFailed)),
        );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<Leg>('leg', leg));
  }
}
