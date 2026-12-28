import 'package:flutter/services.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../domain/geo.dart';
import 'map_geojson.dart';

/// Layer of the stops.
const String stopsLayer = 'stops';

/// Layer of the buses.
const String busLayer = 'buses';
const String _routeLayer = 'route';
const String _meLayer = 'me';
const String _busColour = '#c62828';
const String _stopColour = '#00695c';
const String _routeColour = '#1565c0';
const String _meColour = '#2962ff';
const double _stopRadius = 5;
const double _meRadius = 8;
const double _routeWidth = 4;
const double _stopMinZoom = 13;

/// What the plugin answers when the map was closed while a call was on its way.
const Set<String> mapClosed = {'MAP_NOT_READY', 'MAP_DISPOSED'};

/// Runs a call of the map, and does nothing when the map is gone.
Future<void> _unlessClosed(Future<void> Function() call) async {
  try {
    await call();
  } on PlatformException catch (failure) {
    if (!mapClosed.contains(failure.code)) {
      rethrow;
    }
  }
}

/// The layers the app adds on top of the map.
class MapLayers {
  /// Creates a [MapLayers].
  new(this.controller);

  /// The MapLibre map.
  final MapLibreMapController controller;

  /// Whether the layers exist.
  bool ready = false;

  /// Adds the sources and layers of the app.
  Future<void> add(GeoJson stops) => _unlessClosed(() => _add(stops));

  Future<void> _add(GeoJson stops) async {
    await controller.addGeoJsonSource(stopsLayer, stops, promoteId: 'code');
    await controller.addGeoJsonSource(_routeLayer, routeShape(null));
    await controller.addGeoJsonSource(
      busLayer,
      busShape(const []),
      promoteId: 'id',
    );
    await controller.addGeoJsonSource(_meLayer, pointShape(null));
    await controller.addLineLayer(
      _routeLayer,
      _routeLayer,
      const LineLayerProperties(
        lineColor: _routeColour,
        lineWidth: _routeWidth,
      ),
    );
    await controller.addCircleLayer(
      stopsLayer,
      stopsLayer,
      const CircleLayerProperties(
        circleColor: _stopColour,
        circleRadius: _stopRadius,
        circleStrokeColor: '#ffffff',
        circleStrokeWidth: 1,
      ),
      minzoom: _stopMinZoom,
    );
    await _addBusLayers();
    ready = true;
    assert(ready, 'layers added');
    assert(stops.isNotEmpty, 'a shape');
  }

  Future<void> _addBusLayers() async {
    assert(!ready, 'added once');
    await controller.addFillExtrusionLayer(
      busLayer,
      busLayer,
      const FillExtrusionLayerProperties(
        fillExtrusionColor: _busColour,
        fillExtrusionHeight: ['get', 'height'],
      ),
    );
    await controller.addCircleLayer(
      _meLayer,
      _meLayer,
      const CircleLayerProperties(
        circleColor: _meColour,
        circleRadius: _meRadius,
      ),
    );
  }

  /// Draws buses and a route.
  Future<void> show(GeoJson buses, GeoJson route) {
    assert(ready, 'layers first');
    assert(buses.isNotEmpty && route.isNotEmpty, 'shapes');
    return _unlessClosed(() async {
      await controller.setGeoJsonSource(busLayer, buses);
      await controller.setGeoJsonSource(_routeLayer, route);
    });
  }

  /// Draws the position of the phone.
  Future<void> me(GeoJson point) =>
      _unlessClosed(() => controller.setGeoJsonSource(_meLayer, point));

  /// Moves the camera one step closer, or one step away.
  Future<void> zoom({required bool closer}) => _unlessClosed(
    () => controller.moveCamera(
      closer ? CameraUpdate.zoomIn() : CameraUpdate.zoomOut(),
    ),
  );

  /// Moves the camera.
  Future<void> look(
    GeoPoint target,
    double bearing,
    double zoom,
    double tilt,
  ) {
    assert(zoom > 0, 'a zoom');
    assert(tilt >= 0, 'a tilt');
    return _unlessClosed(
      () => controller.moveCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(target.latitude, target.longitude),
            zoom: zoom,
            tilt: tilt,
            bearing: bearing,
          ),
        ),
      ),
    );
  }
}
