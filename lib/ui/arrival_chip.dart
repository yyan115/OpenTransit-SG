import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/arrival.dart';
import '../domain/countdown.dart';
import '../l10n/app_localizations.dart';
import 'format.dart';

const double _barHeight = 4;
const double _gap = 4;
const double _iconSize = 16;
const double _minWidth = 72;

/// Colours from the LTA guide, dark enough for text contrast on light themes.
Color crowdColor(CrowdLevel level, Brightness brightness) {
  assert(CrowdLevel.values.contains(level), 'a level');
  assert(Brightness.values.contains(brightness), 'a brightness');
  final light = brightness == Brightness.light;
  return switch (level) {
    CrowdLevel.seatsAvailable =>
      light ? Colors.green.shade800 : Colors.green.shade300,
    CrowdLevel.standingAvailable =>
      light ? Colors.orange.shade900 : Colors.orange.shade300,
    CrowdLevel.limitedStanding =>
      light ? Colors.red.shade800 : Colors.red.shade300,
    CrowdLevel.unknown => light ? Colors.grey.shade700 : Colors.grey.shade400,
  };
}

/// One coming bus with its crowding, deck and wheelchair access. The bar is
/// longer when the bus is fuller, so colour is not the only sign.
class ArrivalChip extends StatelessWidget {
  /// Creates an [ArrivalChip].
  const new(this.arrival, this.value, {super.key});

  /// The bus.
  final Arrival arrival;

  /// Time left.
  final Countdown value;

  @override
  Widget build(BuildContext context) {
    assert(arrival.trip.service.isNotEmpty, 'a service');
    assert(value is! Departed, 'departed buses are not drawn');
    final AppLocalizations text = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final Color color = crowdColor(arrival.vehicle.crowd, theme.brightness);
    return Semantics(
      label: arrivalDescription(text, arrival, value),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: _minWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _time(text, theme),
            const SizedBox(height: _gap),
            _CrowdBar(arrival.vehicle.crowd, color),
            const SizedBox(height: _gap),
            _facts(theme),
          ],
        ),
      ),
    );
  }

  Widget _time(AppLocalizations text, ThemeData theme) => Text(
    countdownText(text, value),
    style: theme.textTheme.titleMedium?.copyWith(
      fontStyle: arrival.timing.monitored ? null : FontStyle.italic,
    ),
  );

  Widget _facts(ThemeData theme) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(_deckMark(arrival.vehicle.deck), style: theme.textTheme.labelSmall),
      if (arrival.vehicle.wheelchair)
        const Icon(Icons.accessible, size: _iconSize),
      if (!arrival.timing.monitored)
        const Icon(Icons.schedule, size: _iconSize),
    ],
  );

  static String _deckMark(DeckType deck) => switch (deck) {
    DeckType.single => 'SD',
    DeckType.double => 'DD',
    DeckType.bendy => 'BD',
    DeckType.unknown => '',
  };

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Arrival>('arrival', arrival))
      ..add(DiagnosticsProperty<Countdown>('value', value));
  }
}

class _CrowdBar extends StatelessWidget {
  /// Creates a [_CrowdBar].
  const new(this.level, this.color);

  final CrowdLevel level;
  final Color color;

  static const double _width = 36;

  @override
  Widget build(BuildContext context) {
    final int share = switch (level) {
      CrowdLevel.seatsAvailable => 1,
      CrowdLevel.standingAvailable => _standing,
      CrowdLevel.limitedStanding => _steps,
      CrowdLevel.unknown => 0,
    };
    assert(share >= 0, 'a share');
    assert(share <= _steps, 'at most full');
    return Container(
      width: _width * share / _steps,
      height: _barHeight,
      color: color,
    );
  }

  static const int _standing = 2;
  static const int _steps = 3;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(EnumProperty<CrowdLevel>('level', level))
      ..add(ColorProperty('color', color));
  }
}
