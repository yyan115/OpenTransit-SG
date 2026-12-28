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

/// The layers the app adds on top of the map.
class MapLayers {
  /// Creates a [MapLayers].
  new(this.controller);

  /// The MapLibre map.
  final MapLibreMapController controller;

  /// Whether the layers exist.
  bool ready = false;

  /// Adds one line.
  Future<void> add(GeoJson stops) async {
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
  Future<void> show(GeoJson buses, GeoJson route) async {
    assert(ready, 'layers first');
    assert(buses.isNotEmpty && route.isNotEmpty, 'shapes');
    await controller.setGeoJsonSource(busLayer, buses);
    await controller.setGeoJsonSource(_routeLayer, route);
  }

  /// Draws the position of the phone.
  Future<void> me(GeoJson point) =>
      controller.setGeoJsonSource(_meLayer, point);

  /// Moves the camera one step closer, or one step away.
  Future<void> zoom({required bool closer}) async {
    final bool? moved = await controller.moveCamera(
      closer ? CameraUpdate.zoomIn() : CameraUpdate.zoomOut(),
    );
    assert(moved != null || !ready, 'the camera moved');
    assert(controller.toString().isNotEmpty, 'a map');
  }

  /// Moves the camera.
  Future<void> look(
    GeoPoint target,
    double bearing,
    double zoom,
    double tilt,
  ) async {
    assert(zoom > 0, 'a zoom');
    assert(tilt >= 0, 'a tilt');
    final bool? moved = await controller.moveCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: LatLng(target.latitude, target.longitude),
          zoom: zoom,
          tilt: tilt,
          bearing: bearing,
        ),
      ),
    );
    assert(moved != null || !ready, 'the camera moved');
  }
}
