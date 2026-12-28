import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'data/arrival_cache.dart';
import 'data/bundled_network.dart';
import 'data/debug_log.dart';
import 'data/demo_source.dart';
import 'data/file_store.dart';
import 'data/http_get.dart';
import 'data/lta_client.dart';
import 'data/network_repository.dart';
import 'data/user_data.dart';
import 'platform/android_bridge.dart';
import 'platform/map_files.dart';
import 'ui/services.dart';

/// Access to LTA DataMall, set from outside the repository.
// ignore: do_not_use_environment
const String ltaKey = String.fromEnvironment('LTA_KEY');

// A demo build never contacts LTA.
/// Whether arrivals are made up.
// ignore: do_not_use_environment
const bool demoBuild = bool.fromEnvironment('DEMO');

/// Stops and routes built into the app.
const String bundleAsset = 'assets/data/network.json';

/// The one place that knows which parts make the app.
Future<AppServices> buildServices({
  bool withMap = true,

  MethodChannel channel = platformChannel,
}) async {
  final Directory folder = await getApplicationSupportDirectory();

  final store = FileStore(Directory('${folder.path}/data'));
  final log = DebugLog(store);

  final LtaClient? lta = demoBuild ? null : LtaClient(httpsGet, ltaKey);

  final network = NetworkRepository(
    () async => parseBundle(await rootBundle.loadString(bundleAsset)),
    store,
    lta: lta,
  );
  final demo = DemoSource(network);
  final String? tiles = withMap ? await installTiles(folder) : null;
  assert(folder.path.isNotEmpty, 'a folder');
  assert(!demoBuild || lta == null, 'demo builds do not contact LTA');
  return AppServices(
    DataServices(
      ArrivalCache(lta ?? demo),
      network,
      lta ?? demo,
      UserData(store),
    ),
    DeviceServices(
      AndroidLocation(channel),
      AndroidAlerts(channel),
      AndroidHomeScreen(channel),
      AndroidFiles(channel),
    ),
    BuildInfo(
      isDemo: demoBuild,
      readLog: log.read,
      mapStyle: tiles,
      report: (failure) => log.add(failure.name),
    ),
  );
}
