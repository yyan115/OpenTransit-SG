import 'dart:async';

import 'package:flutter/widgets.dart';

import 'alert_runner.dart';
import 'composition.dart';
import 'platform/android_bridge.dart';
import 'ui/app.dart';
import 'ui/app_model.dart';

Future<void> main() async {
  assert(!demoBuild || ltaKey.isEmpty, 'demo builds do not contact LTA');
  assert(platformChannel.name.isNotEmpty, 'a channel');
  final WidgetsBinding _ = WidgetsFlutterBinding.ensureInitialized();
  final model = AppModel(await buildServices());
  unawaited(model.load());
  runApp(TransitApp(model, openStop: await launchStop()));
}

/// Started by the alert service of Android, without a screen.
@pragma('vm:entry-point')
Future<void> alertMain(List<String> arguments) => runAlert(arguments);
