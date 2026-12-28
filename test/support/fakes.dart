import 'dart:async';

import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/notice.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:opentransit_sg/domain/search.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:opentransit_sg/domain/transit.dart';

import 'sample.dart';

const Duration _fiveMinutes = Duration(minutes: 5);

class FakeArrivals implements ArrivalSource {
  new([this.answer]);

  ArrivalBoard Function(String stopCode)? answer;
  TransitFailure? failure;
  final List<String> asked = [];

  @override
  Future<ArrivalBoard> arrivals(String stopCode) async {
    asked.add(stopCode);
    final TransitFailure? broken = failure;
    if (broken != null) {
      throw broken;
    }
    return answer?.call(stopCode) ??
        boardOf(stopCode, [arrivalIn(_fiveMinutes)]);
  }
}

class FakeNetwork implements NetworkSource {
  new({this.value, this.origin = NetworkOrigin.lta});

  TransitNetwork? value;

  @override
  NetworkOrigin origin;

  @override
  Future<TransitNetwork> network() async => value ??= sampleNetwork();

  @override
  Future<List<Place>> places() async => samplePlaces();

  @override
  Future<String> mapDataDate() async => '2026-12-28';
}

class FakeNotices implements NoticeSource {
  List<ServiceNotice> value = [];
  TransitFailure? failure;

  @override
  Future<List<ServiceNotice>> notices() async {
    final TransitFailure? broken = failure;
    if (broken != null) {
      throw broken;
    }
    return value;
  }
}

class MemoryStore implements DocumentStore {
  final Map<String, String> files = {};

  @override
  Future<String?> read(String name) async => files[name];

  @override
  Future<void> write(String name, String content) async {
    files[name] = content;
  }
}

class FakeUserStore implements UserStore {
  Favourites saved = Favourites();
  AppSettings chosen = const AppSettings();

  @override
  Future<Favourites> favourites() async => saved;

  @override
  Future<void> saveFavourites(Favourites favourites) async {
    saved = favourites;
  }

  @override
  Future<AppSettings> settings() async => chosen;

  @override
  Future<void> saveSettings(AppSettings settings) async {
    chosen = settings;
  }
}

class FakeLocation implements LocationPort {
  new([this.fixes = const []]);

  List<GeoPoint?> fixes;
  int asked = 0;

  @override
  Future<GeoPoint?> current() async {
    if (fixes.isEmpty) {
      return null;
    }
    final GeoPoint? fix =
        fixes[asked < fixes.length ? asked : fixes.length - 1];
    asked++;
    return fix;
  }
}

class FakeAlerts implements AlertPort {
  final List<String> started = [];
  bool works = true;

  @override
  Future<bool> start(String request) async {
    started.add(request);
    return works;
  }

  @override
  Future<void> stop() async => started.clear();

  @override
  Future<String?> active() async => started.lastOrNull;

  final List<DateTime> reminders = [];

  @override
  Future<void> remind(DateTime time, String title, String text) async {
    reminders.add(time);
  }
}

class FakeHomeScreen implements HomeScreenPort {
  String? widget;
  Map<String, String> shortcuts = {};

  /// A launcher that has not answered yet, when set.
  Completer<void>? held;

  @override
  Future<void> showOnWidget(String content) async {
    widget = content;
  }

  @override
  Future<void> setShortcuts(Map<String, String> stops) async {
    shortcuts = stops;
    await held?.future;
  }
}

class FakeFiles implements FilePort {
  final Map<String, String> saved = {};
  String? toOpen;
  bool works = true;

  @override
  Future<bool> save(String name, String content) async {
    saved[name] = content;
    return works;
  }

  @override
  Future<String?> open() async => toOpen;
}
