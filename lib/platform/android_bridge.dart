import 'package:flutter/services.dart';

import '../domain/geo.dart';
import '../domain/ports.dart';

/// Android code of the app. No Google Play services.
const MethodChannel platformChannel = MethodChannel('opentransit/platform');

/// Position from Android, without Google services.
class AndroidLocation implements LocationPort {
  /// Creates an [AndroidLocation].
  const new([this.channel = platformChannel]);

  /// Channel to the Android code.
  final MethodChannel channel;

  @override
  Future<GeoPoint?> current() async {
    final List<double>? fix = await channel.invokeListMethod<double>(
      'location',
    );
    if (fix == null || fix.length != _coordinates) {
      return null;
    }
    final double latitude = fix.first;
    final double longitude = fix.last;
    if (latitude.abs() > maxLatitude || longitude.abs() > maxLongitude) {
      return null;
    }
    assert(latitude.isFinite, 'a latitude');
    assert(longitude.isFinite, 'a longitude');
    return GeoPoint(latitude, longitude);
  }

  static const int _coordinates = 2;
}

/// The alert service of Android.
class AndroidAlerts implements AlertPort {
  /// Creates an [AndroidAlerts].
  const new([this.channel = platformChannel]);

  /// Channel to the Android code.
  final MethodChannel channel;

  @override
  Future<bool> start(String request) async {
    assert(request.isNotEmpty, 'a request');
    final bool? started = await channel.invokeMethod<bool>(
      'startAlert',
      request,
    );
    assert(started != null || !request.contains('\n'), 'one line');
    return started ?? false;
  }

  @override
  Future<void> stop() => channel.invokeMethod<void>('stopAlert');

  @override
  Future<String?> active() => channel.invokeMethod<String>('activeAlert');

  @override
  Future<void> remind(DateTime time, String title, String text) {
    assert(title.isNotEmpty, 'a title');
    assert(text.isNotEmpty, 'a message');
    return channel.invokeMethod<void>('remind', {
      'at': time.millisecondsSinceEpoch,
      'title': title,
      'text': text,
    });
  }
}

/// The widget and launcher shortcuts of Android.
class AndroidHomeScreen implements HomeScreenPort {
  /// Creates an [AndroidHomeScreen].
  const new([this.channel = platformChannel]);

  /// Channel to the Android code.
  final MethodChannel channel;

  @override
  Future<void> showOnWidget(String content) =>
      channel.invokeMethod<void>('widget', content);

  @override
  Future<void> setShortcuts(Map<String, String> stops) =>
      channel.invokeMethod<void>('shortcuts', stops);
}

/// The file picker of Android.
class AndroidFiles implements FilePort {
  /// Creates an [AndroidFiles].
  const new([this.channel = platformChannel]);

  /// Channel to the Android code.
  final MethodChannel channel;

  @override
  Future<bool> save(String name, String content) async {
    assert(name.isNotEmpty, 'a file name');
    final bool? saved = await channel.invokeMethod<bool>('saveFile', {
      'name': name,
      'content': content,
    });
    assert(saved != null || name.isNotEmpty, 'an answer');
    return saved ?? false;
  }

  @override
  Future<String?> open() => channel.invokeMethod<String>('openFile');
}

/// The stop that a shortcut or the widget asked for.
Future<String?> launchStop([MethodChannel channel = platformChannel]) =>
    channel.invokeMethod<String>('launchStop');
