import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/notice.dart';
import '../domain/ports.dart';
import '../l10n/app_localizations.dart';

const double _padding = 12;

/// A message across the top of a list.
class InfoBanner extends StatelessWidget {
  /// Creates an [InfoBanner].
  const new(this.icon, this.message, {this.detail, super.key});

  /// Symbol shown.
  final IconData icon;

  /// Details.
  final String message;

  /// Second line.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    assert(detail == null || detail != message, 'the detail adds something');
    assert(message.isNotEmpty, 'a message');
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      child: ColoredBox(
        color: colors.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(_padding),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: colors.onSecondaryContainer),
              const SizedBox(width: _padding),
              Expanded(child: _text(context, colors.onSecondaryContainer)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _text(BuildContext context, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(message, style: TextStyle(color: color)),
      if (detail case final more? when more.isNotEmpty)
        Text(more, style: TextStyle(color: color)),
    ],
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<IconData>('icon', icon))
      ..add(StringProperty('message', message))
      ..add(StringProperty('detail', detail));
  }
}

/// The warnings that belong at the top of the home screen.
List<Widget> statusBanners(
  AppLocalizations text,
  NetworkOrigin origin,
  List<ServiceNotice> notices, {
  required bool isDemo,
}) => [
  if (isDemo) InfoBanner(Icons.science_outlined, text.demoBanner),
  if (origin == NetworkOrigin.bundled)
    InfoBanner(Icons.map_outlined, text.bundledNetwork),
  if (origin == NetworkOrigin.savedLta)
    InfoBanner(Icons.history, text.savedNetwork),
  for (final notice in notices)
    InfoBanner(
      notice.kind == NoticeKind.train
          ? Icons.train
          : Icons.water_damage_outlined,
      notice.kind == NoticeKind.train
          ? '${text.trainDisruption} ${notice.title}'
          : notice.title,
      detail: notice.message,
    ),
];
