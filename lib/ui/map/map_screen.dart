import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/arrival.dart';
import '../../domain/geo.dart';
import '../../domain/geo_path.dart';
import '../../domain/tracking.dart';
import '../../domain/transit.dart';
import '../../l10n/app_localizations.dart';
import '../app_model.dart';
import '../board_model.dart';
import '../services.dart';
import '../stop_screen.dart';
import 'map_geojson.dart';
import 'map_layers.dart';
import 'map_model.dart';
import 'map_style.dart';

const Duration _frame = Duration(milliseconds: 100);
const LatLng _centre = LatLng(1.3521, 103.8198);
const double _startZoom = 11;
const double _stopZoom = 16;
const double _followZoom = 17;
const double _followTilt = 60;
const double _startTilt = 45;
const double _spacing = 8;

/// The 3D map with stops and moving buses.
class MapScreen extends StatefulWidget {
  /// Creates a [MapScreen].
  const new({this.active = true, super.key});

  /// Whether the screen is shown.
  final bool active;

  @override
  State<MapScreen> createState() => _MapScreenState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<bool>('active', active));
  }
}

class _MapScreenState extends State<MapScreen> {
  MapModel? _model;
  BoardModel? _board;
  MapLayers? _layers;
  Timer? _animation;

  @override
  void didChangeDependencies() {
    assert(context.mounted, 'on screen');
    assert(_model == null || _model!.network.stops.isNotEmpty, 'stops');
    super.didChangeDependencies();
    final AppModel app = AppScope.of(context);
    final TransitNetwork? network = app.network;
    if (_model == null && network != null) {
      _model = MapModel(network, clock: app.services.info.clock);
    }
    _sync();
  }

  @override
  void didUpdateWidget(MapScreen oldWidget) {
    assert(oldWidget != widget, 'a new widget');
    assert(context.mounted, 'on screen');
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    assert(context.mounted, 'on screen');
    assert(_board == null || _model != null, 'a board needs a model');
    final bool current = ModalRoute.of(context)?.isCurrent ?? true;
    if (widget.active && current) {
      _board?.start();
      _animation ??= Timer.periodic(_frame, (_) => unawaited(_draw()));
    } else {
      _board?.stop();
      _animation?.cancel();
      _animation = null;
    }
  }

  @override
  void dispose() {
    assert(mounted, 'still on screen');
    assert(_board == null || _model != null, 'a board needs a model');
    _animation?.cancel();
    _board?.dispose();
    _model?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(context.mounted, 'on screen');
    assert(_board == null || _model != null, 'a board needs a model');
    final AppModel app = AppScope.of(context);
    final AppLocalizations text = AppLocalizations.of(context);
    final MapModel? model = _model;
    final String? tiles = app.services.info.mapStyle;
    return Scaffold(
      appBar: AppBar(title: Text(text.map)),
      body: model == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                if (tiles != null) _map(context, tiles),
                Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(_spacing),
                    child: _buttons(context),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: ListenableBuilder(
                    listenable: model,
                    builder: (context, _) => _panel(context, model),
                  ),
                ),
              ],
            ),
    );
  }

  /// One tap does what a pinch does, for riders who cannot pinch.
  Widget _buttons(BuildContext context) {
    final AppLocalizations text = AppLocalizations.of(context);
    assert(context.mounted, 'on screen');
    assert(text.zoomIn != text.zoomOut, 'two different buttons');
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: _spacing,
      children: [
        FloatingActionButton.small(
          heroTag: text.zoomIn,
          onPressed: () => unawaited(_layers?.zoom(closer: true)),
          tooltip: text.zoomIn,
          child: const Icon(Icons.add),
        ),
        FloatingActionButton.small(
          heroTag: text.zoomOut,
          onPressed: () => unawaited(_layers?.zoom(closer: false)),
          tooltip: text.zoomOut,
          child: const Icon(Icons.remove),
        ),
        FloatingActionButton(
          heroTag: text.centreOnMe,
          onPressed: () => unawaited(_centreOnMe()),
          tooltip: text.centreOnMe,
          child: const Icon(Icons.my_location),
        ),
      ],
    );
  }

  Widget _map(BuildContext context, String tiles) {
    assert(tiles.startsWith('/'), 'a file on the phone');
    assert(context.mounted, 'on screen');
    final dark = Theme.of(context).brightness == Brightness.dark;
    final MapColours colours = dark ? MapColours.dark : MapColours.light;
    final String label = dark ? MapColours.light.land : MapColours.dark.land;
    return MapLibreMap(
      styleString: mapStyle(tiles, colours, label),
      initialCameraPosition: const CameraPosition(
        target: _centre,
        zoom: _startZoom,
        tilt: _startTilt,
      ),
      trackCameraPosition: true,
      // The app draws its own layers and needs none of the plugin.
      annotationOrder: const [],
      attributionEnabled: false,
      onMapCreated: _created,
      onStyleLoadedCallback: () => unawaited(_styled()),
    );
  }

  void _created(MapLibreMapController controller) {
    assert(mounted, 'on screen');
    assert(_layers == null || !_layers!.ready, 'one map');
    _layers = MapLayers(controller);
    controller.onFeatureTapped.add((point, at, id, layer, annotation) {
      if (layer == stopsLayer) {
        _select(id);
      }
      if (layer == busLayer) {
        _model?.follow(int.tryParse(id));
      }
    });
  }

  Future<void> _styled() async {
    assert(_model != null, 'a model');
    assert(_layers != null, 'a map');
    final MapModel model = _model!;
    final MapLayers layers = _layers!;
    await layers.add(stopsShape(model.network.stops.values));
    await _draw();
  }

  void _select(String stopCode) {
    assert(stopCode.isNotEmpty, 'a stop');
    assert(mounted, 'on screen');
    final MapModel? model = _model;
    if (model == null || !model.network.stops.containsKey(stopCode)) {
      return;
    }
    final AppModel app = AppScope.of(context);
    model.select(stopCode);
    _board?.dispose();
    final board = BoardModel(app.services.data.arrivals, stopCode);
    board.addListener(() {
      final ArrivalBoard? next = board.board;
      if (next != null) {
        model.onBoard(next);
      }
    });
    _board = board;
    _sync();
  }

  Future<void> _draw() async {
    assert(mounted || _animation == null, 'no frames after closing');
    final MapModel? model = _model;
    final MapLayers? layers = _layers;
    if (model == null || layers == null || !layers.ready) {
      return;
    }
    final DateTime now = model.clock();
    await layers.show(
      busShape(model.drawn(now)),
      routeShape(model.pathOf(model.service)),
    );
    final PathPosition? followed = model.followedAt(now);
    if (followed != null) {
      await layers.look(
        followed.point,
        followed.bearing,
        _followZoom,
        _followTilt,
      );
    }
  }

  Future<void> _centreOnMe() async {
    assert(mounted, 'on screen');

    final AppModel app = AppScope.of(context);
    final GeoPoint? here = await app.services.device.location.current();
    final MapLayers? layers = _layers;
    // A slow phone can be asked before the map has its layers.
    if (here == null || layers == null || !layers.ready || !mounted) {
      return;
    }
    await layers.me(pointShape(here));
    await layers.look(here, 0, _stopZoom, _startTilt);
    final List<BusStop>? nearest = _model?.network.stopsNear(here, limit: 1);
    if (nearest != null && nearest.isNotEmpty) {
      _select(nearest.first.code);
    }
  }

  /// The chosen stop with its buses, which also works without the map.
  Widget _panel(BuildContext context, MapModel model) {
    assert(context.mounted, 'on screen');
    assert(
      model.buses.map((b) => b.id).toSet().length == model.buses.length,
      'unique buses',
    );
    final AppLocalizations text = AppLocalizations.of(context);
    final AppModel app = AppScope.of(context);
    final String? stop = model.stop;
    if (stop == null) {
      return Card(child: ListTile(title: Text(text.chooseService)));
    }
    final Set<String> services = {for (final bus in model.buses) bus.service};
    return Card(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(app.stopName(stop)),
            onTap: () => Navigator.of(context).push(StopScreen.route(stop)),
          ),
          Wrap(
            spacing: _spacing,
            children: [
              for (final service in services)
                ChoiceChip(
                  label: Text(text.busMarker(service)),
                  selected: model.service == service,
                  onSelected: (on) =>
                      model.select(stop, route: on ? service : null),
                ),
              if (services.isNotEmpty) _followButton(context, model),
            ],
          ),
        ],
      ),
    );
  }

  Widget _followButton(BuildContext context, MapModel model) {
    assert(context.mounted, 'on screen');
    assert(model.followed == null || model.followed! >= 0, 'a bus number');
    final AppLocalizations text = AppLocalizations.of(context);
    final following = model.followed != null;
    final TrackedBus? candidate = model.buses
        .where((b) => model.service == null || b.service == model.service)
        .firstOrNull;
    return TextButton.icon(
      onPressed: candidate == null
          ? null
          : () => model.follow(following ? null : candidate.id),
      icon: const Icon(Icons.videocam_outlined),
      label: Text(following ? text.stopFollowing : text.follow),
    );
  }
}
