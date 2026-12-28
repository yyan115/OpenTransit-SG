/// A small town with answers in the form of LTA, so that the device tests use
/// the real client, parser, storage and screens without a connection.
library;

import 'dart:convert';

import 'package:opentransit_sg/data/http_get.dart';

/// Where the emulator says it is, which is the first stop of the town.
const double townLatitude = 1.3;
const double townLongitude = 103.8;
const double _apart = 0.004;
const int _ok = 200;
const int _broken = 500;
const int _stops = 6;
const int _disrupted = 2;

/// The stop that LTA answers with an error.
const String brokenStop = '10005';

/// Codes of the stops from west to east.
final List<String> townStops = [for (var i = 1; i <= _stops; i++) '1000$i'];

double _longitude(int index) => townLongitude + index * _apart;

/// The map data that the town uses in place of the one in the app.
String townBundle() => jsonEncode({
  'date': '2026-12-28',
  'stops': [
    for (var i = 0; i < _stops; i++)
      [
        townStops[i],
        'Town Stop ${i + 1}',
        'Town Road',
        townLatitude,
        _longitude(i),
      ],
  ],
  'patterns': [
    {'s': '1', 'd': 1, 'stops': townStops, 'path': ''},
    {'s': '2', 'd': 1, 'stops': townStops, 'path': ''},
  ],
  'places': [
    ['Town Mall', townLatitude, townLongitude],
  ],
});

const int _digits = 2;

String _hhmm(DateTime time) => [
  time.hour,
  time.minute,
].map((part) => '$part'.padLeft(_digits, '0')).join();

/// Hours around the present moment, so that a bus service always runs, or
/// hours that start later.
Map<String, String> _hours(Duration from, Duration to) {
  final now = DateTime.now();
  return {
    for (final day in const ['WD', 'SAT', 'SUN']) ...{
      '${day}_FirstBus': _hhmm(now.add(from)),
      '${day}_LastBus': _hhmm(now.add(to)),
    },
  };
}

const Duration _before = Duration(hours: -2);
const Duration _after = Duration(hours: 2);
const Duration _later = Duration(hours: 3);
const Duration _muchLater = Duration(hours: 4);
const Duration _soon = Duration(minutes: 3);
const Duration _next = Duration(minutes: 9);

Map<String, Object> _route(String service, int index, String stop) => {
  'ServiceNo': service,
  'Direction': 1,
  'StopSequence': index + 1,
  'BusStopCode': stop,
  ...service == '9' ? _hours(_later, _muchLater) : _hours(_before, _after),
};

Map<String, Object> _bus(Duration wait, {required bool wheelchair}) => {
  'EstimatedArrival': DateTime.now().toUtc().add(wait).toIso8601String(),
  'Monitored': 1,
  'Latitude': '$townLatitude',
  'Longitude': '$townLongitude',
  'DestinationCode': townStops.last,
  'Load': 'SEA',
  'Type': 'DD',
  'Feature': wheelchair ? 'WAB' : '',
};

List<Object> _busStops() => [
  for (var i = 0; i < _stops; i++)
    {
      'BusStopCode': townStops[i],
      'Description': 'Town Stop ${i + 1}',
      'RoadName': 'Town Road',
      'Latitude': townLatitude,
      'Longitude': _longitude(i),
    },
];

Object _answer(Uri uri) => switch (uri.pathSegments.last) {
  'BusStops' => {'value': _busStops()},
  'BusServices' => {
    'value': [
      {
        'ServiceNo': '1',
        'AM_Peak_Freq': '7-9',
        'AM_Offpeak_Freq': '7-9',
        'PM_Peak_Freq': '7-9',
        'PM_Offpeak_Freq': '7-9',
      },
    ],
  },
  'BusRoutes' => {
    'value': [
      for (var i = 0; i < _stops; i++) ...[
        _route('1', i, townStops[i]),
        _route('2', i, townStops[i]),
      ],
      _route('9', 0, townStops.last),
    ],
  },
  'BusArrival' => {
    'BusStopCode': uri.queryParameters['BusStopCode']!,
    'Services': [
      {
        'ServiceNo': '1',
        'NextBus': _bus(_soon, wheelchair: true),
        'NextBus2': _bus(_next, wheelchair: true),
      },
      {'ServiceNo': '2', 'NextBus': _bus(_next, wheelchair: false)},
    ],
  },
  'TrainServiceAlerts' => {
    'value': {
      'Status': _disrupted,
      'AffectedSegments': [
        {'Line': 'NEL'},
      ],
      'Message': [
        {'Content': 'Free bus rides'},
      ],
    },
  },
  _ => {
    'value': [
      {'headline': 'Flash Flood Alert', 'msgType': 'Alert'},
    ],
  },
};

/// Answers every request and counts those for arrivals.
class TownLta {
  /// How often arrivals were asked for.
  int asked = 0;

  /// Stands in for the request to LTA.
  Future<HttpReply> get(Uri uri, Map<String, String> headers) async {
    assert(uri.scheme == 'https', 'over TLS');
    assert(headers.isNotEmpty, 'with headers');
    if (uri.pathSegments.last == 'BusArrival') {
      asked++;
      if (uri.queryParameters['BusStopCode'] == brokenStop) {
        return const HttpReply(_broken, '{}');
      }
    }
    return HttpReply(_ok, jsonEncode(_answer(uri)));
  }
}
