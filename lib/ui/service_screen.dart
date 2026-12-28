import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/schedule.dart';
import '../domain/transit.dart';
import '../l10n/app_localizations.dart';
import 'app_model.dart';
import 'format.dart';
import 'services.dart';
import 'stop_screen.dart';

/// The stops of a service in each direction.
class ServiceScreen extends StatefulWidget {
  /// Creates a [ServiceScreen].
  const new(this.service, {super.key});

  /// Service number.
  final String service;

  /// The route to this screen.
  static Route<void> route(String service) =>
      MaterialPageRoute(builder: (_) => ServiceScreen(service));

  @override
  State<ServiceScreen> createState() => _ServiceScreenState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(StringProperty('service', service));
  }
}

class _ServiceScreenState extends State<ServiceScreen> {
  var _direction = 0;

  @override
  Widget build(BuildContext context) {
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final List<ServicePattern> patterns =
        app.network?.patternsOf(widget.service) ?? const [];
    assert(widget.service.isNotEmpty, 'a service');
    assert(_direction >= 0, 'a direction');
    final ServicePattern? chosen = patterns.isEmpty
        ? null
        : patterns[_direction % patterns.length];
    return Scaffold(
      appBar: AppBar(title: Text('${text.route} ${widget.service}')),
      body: chosen == null
          ? ListTile(title: Text(text.noResults))
          : Column(
              children: [
                if (patterns.length > 1) _directions(context, patterns),
                Expanded(child: _stops(context, chosen)),
              ],
            ),
    );
  }

  Widget _directions(BuildContext context, List<ServicePattern> patterns) {
    assert(patterns.length > 1, 'a choice of directions');
    assert(patterns.every((p) => p.service == widget.service), 'one service');
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    return SegmentedButton<int>(
      segments: [
        for (var i = 0; i < patterns.length; i++)
          ButtonSegment(
            value: i,
            label: Text(
              text.towards(app.stopName(patterns[i].destinationCode)),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      selected: {_direction % patterns.length},
      onSelectionChanged: (choice) => setState(() => _direction = choice.first),
    );
  }

  Widget _stops(BuildContext context, ServicePattern pattern) {
    assert(pattern.service == widget.service, 'the service');
    assert(pattern.stops.isNotEmpty, 'stops');
    final AppModel app = AppScope.of(context);
    final DateTime day = app.services.info.clock();
    return ListView.builder(
      itemCount: pattern.stops.length,
      itemBuilder: (context, index) {
        final RouteStop stop = pattern.stops[index];
        final OperatingHours? hours = stop.hours?.at(day);
        return ListTile(
          leading: Text('${index + 1}'),
          title: Text(app.stopName(stop.stopCode)),
          subtitle: hours == null
              ? null
              : Text(
                  '${clockText(hours.first)} · ${clockText(hours.last)}',
                ),
          onTap: () =>
              Navigator.of(context).push(StopScreen.route(stop.stopCode)),
        );
      },
    );
  }
}
