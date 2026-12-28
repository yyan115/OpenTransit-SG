import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/settings.dart';
import '../l10n/app_localizations.dart';
import 'app_model.dart';
import 'home_screen.dart';
import 'map/map_screen.dart';
import 'services.dart';
import 'settings_screen.dart';
import 'stop_screen.dart';
import 'trips_screen.dart';

const Color _seed = Color(0xFF00695C);

/// The app with its theme and navigation.
class TransitApp extends StatelessWidget {
  /// Creates a [TransitApp].
  const new(this.model, {this.openStop, super.key});

  /// State of the app.
  final AppModel model;

  /// A stop to show first, from a shortcut or the widget.
  final String? openStop;

  @override
  Widget build(BuildContext context) => AppScope(
    notifier: model,
    child: ListenableBuilder(
      listenable: model,
      builder: (context, _) => MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).appName,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: switch (model.settings.theme) {
          ThemeChoice.system => ThemeMode.system,
          ThemeChoice.light => ThemeMode.light,
          ThemeChoice.dark => ThemeMode.dark,
        },
        home: RootScreen(openStop: openStop),
      ),
    ),
  );

  static ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    ),
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<AppModel>('model', model))
      ..add(StringProperty('openStop', openStop));
  }
}

/// The four sections of the app. Each keeps its state when another is shown.
class RootScreen extends StatefulWidget {
  /// Creates a [RootScreen].
  const new({this.openStop, super.key});

  /// Stop to open first.
  final String? openStop;

  @override
  State<RootScreen> createState() => _RootScreenState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(StringProperty('openStop', openStop));
  }
}

class _RootScreenState extends State<RootScreen> {
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () => unawaited(AppScope.of(context).refreshAlert()),
  );
  var _index = 0;
  final _visited = <int>{0};

  @override
  void initState() {
    assert(_index == 0, 'the first section');
    super.initState();
    assert(!_lifecycle.toString().contains('disposed'), 'listening');
    final String? stop = widget.openStop;
    if (stop != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).push(StopScreen.route(stop));
        }
      });
    }
  }

  @override
  void dispose() {
    assert(_index >= 0, 'a section');
    assert(_visited.isNotEmpty, 'sections were opened');
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations text = AppLocalizations.of(context);
    assert(_index >= 0, 'a section');
    assert(_visited.contains(_index), 'the section was opened');
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(active: _index == 0),
          if (_visited.contains(_map))
            MapScreen(active: _index == _map)
          else
            const SizedBox(),
          if (_visited.contains(_trips))
            const TripsScreen()
          else
            const SizedBox(),
          if (_visited.contains(_last))
            const SettingsScreen()
          else
            const SizedBox(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() {
          _index = index;
          final bool _ = _visited.add(index);
        }),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home), label: text.home),
          NavigationDestination(icon: const Icon(Icons.map), label: text.map),
          NavigationDestination(
            icon: const Icon(Icons.alt_route),
            label: text.trips,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings),
            label: text.settings,
          ),
        ],
      ),
    );
  }

  static const int _map = 1;
  static const int _trips = 2;
  static const int _last = 3;
}
