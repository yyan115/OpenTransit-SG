import 'package:flutter/widgets.dart';

import '../domain/failure.dart';
import '../domain/ports.dart';
import 'app_model.dart';

/// Where data comes from.
class DataServices {
  /// Creates a [DataServices].
  const new(this.arrivals, this.network, this.notices, this.store);

  /// Arrivals at stops.
  final ArrivalSource arrivals;

  /// Stops and routes.
  final NetworkSource network;

  /// Disruption notices.
  final NoticeSource notices;

  /// Favourites and settings.
  final UserStore store;
}

/// What the phone does for the app.
class DeviceServices {
  /// Creates a [DeviceServices].
  const new(this.location, this.alerts, this.home, this.files);

  /// Position of the phone.
  final LocationPort location;

  /// Alert service.
  final AlertPort alerts;

  /// Widget and shortcuts.
  final HomeScreenPort home;

  /// File picker.
  final FilePort files;
}

/// What this build is like.
class BuildInfo {
  /// Creates a [BuildInfo].
  const new({
    required this.isDemo,
    required this.readLog,
    this.clock = DateTime.now,
    this.mapStyle,
    this.report = _silent,
  });

  static void _silent(TransitFailure failure) {}

  /// Writes a failure to the local log.
  final void Function(TransitFailure) report;

  /// True when arrival times are made up.
  final bool isDemo;

  /// The local log.
  final Future<String> Function() readLog;

  /// The current time.
  final Clock clock;

  /// Path of the offline map style, or null where no map can be drawn.
  final String? mapStyle;
}

/// Every service the screens use.
class AppServices {
  /// Creates an [AppServices].
  const new(this.data, this.device, this.info);

  /// Data sources.
  final DataServices data;

  /// Phone features.
  final DeviceServices device;

  /// Build information.
  final BuildInfo info;
}

/// Gives every screen the services and the shared state.
class AppScope extends InheritedNotifier<AppModel> {
  /// Creates an [AppScope].
  const new({required super.notifier, required super.child, super.key});

  /// The state above [context].
  static AppModel of(BuildContext context) {
    assert(context.mounted, 'on screen');
    final AppScope? scope = context
        .dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'the scope is above every screen');
    return scope!.notifier!;
  }
}
