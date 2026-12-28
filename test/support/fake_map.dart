import 'dart:core';
import 'dart:core' as core;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:maplibre_gl_platform_interface/maplibre_gl_platform_interface.dart';

/// A map that records what the app draws, so tests need no native view.
class FakeMap extends MapLibrePlatform {
  /// Makes every map widget use this fake.
  factory install() {
    final map = FakeMap._();
    MapLibrePlatform.createInstance = () => map;
    return map;
  }

  new _();

  final Map<String, Object?> sources = {};
  final List<core.Symbol> calls = [];
  int cameraMoves = 0;

  /// Code of the failure of every change of the map, or null when it works.
  String? failure;

  void _fail() {
    final String? code = failure;
    if (code != null) {
      throw PlatformException(code: code);
    }
  }

  final List<Object?> camera = [];

  /// The sources in the order they were added.
  final List<String> added = [];
  Map<String, dynamic> created = const {};

  @override
  Widget buildView(
    Map<String, dynamic> creationParams,
    OnPlatformViewCreatedCallback onPlatformViewCreated,
    Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers,
  ) {
    created = creationParams;
    return _Ready(onPlatformViewCreated);
  }

  @override
  Future<void> initPlatform(int id) async {}

  @override
  Future<void> addGeoJsonSource(
    String sourceId,
    Map<String, dynamic> geojson, {
    String? promoteId,
  }) async {
    added.add(sourceId);
    sources[sourceId] = geojson;
  }

  @override
  Future<void> setGeoJsonSource(
    String sourceId,
    Map<String, dynamic> geojson,
  ) async {
    _fail();
    // The map of a phone refuses a source that was never added.
    if (!sources.containsKey(sourceId)) {
      throw PlatformException(code: 'SOURCE_NOT_FOUND');
    }
    sources[sourceId] = geojson;
  }

  @override
  Future<bool?> moveCamera(CameraUpdate cameraUpdate) async {
    _fail();
    cameraMoves++;
    camera.add(cameraUpdate.toJson());
    return true;
  }

  void loadStyle() => onMapStyleLoadedPlatform(null);

  void tap(String layer, String id) => onFeatureTappedPlatform({
    'id': id,
    'layerId': layer,
    'point': const Point<double>(0, 0),
    'latLng': const LatLng(0, 0),
  });

  List<Object?> features(String source) {
    final Object? shape = sources[source];
    return shape is Map<String, Object?>
        ? shape['features']! as List<Object?>
        : const [];
  }

  @override
  Object? noSuchMethod(Invocation invocation) {
    calls.add(invocation.memberName);
    return Future<void>.value();
  }
}

class _Ready extends StatefulWidget {
  const new(this.onCreated);

  final OnPlatformViewCreatedCallback onCreated;

  @override
  State<_Ready> createState() => _ReadyState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      ObjectFlagProperty<OnPlatformViewCreatedCallback>.has(
        'onCreated',
        onCreated,
      ),
    );
  }
}

class _ReadyState extends State<_Ready> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onCreated(0));
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
