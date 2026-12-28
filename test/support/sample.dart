import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/geo.dart';
import 'package:opentransit_sg/domain/geo_path.dart';
import 'package:opentransit_sg/domain/schedule.dart';
import 'package:opentransit_sg/domain/search.dart';
import 'package:opentransit_sg/domain/transit.dart';

/// A small made up town. Stops lie on a line running east, 400 m apart.
const double baseLatitude = 1.3;
const double baseLongitude = 103.8;
const double stepDegrees = 0.0036;
const int firstMinute = 330;
const int lastMinute = 1410;
const int minutesBetweenStops = 3;
const int noon = 12;
const int year = 2026;
const int december = 12;
const int mondayDay = 28;
const int saturdayDay = 26;
const int sundayDay = 27;

/// Monday 28 December 2026 at noon.
final DateTime monday = DateTime(year, december, mondayDay, noon);
final DateTime saturday = DateTime(year, december, saturdayDay, noon);
final DateTime sunday = DateTime(year, december, sundayDay, noon);

DateTime fixedClock() => monday;

GeoPoint pointAt(int step, {int north = 0}) => GeoPoint(
  baseLatitude + north * stepDegrees,
  baseLongitude + step * stepDegrees,
);

BusStop stopAt(String code, int step, {int north = 0}) =>
    BusStop(code, 'Stop $code', 'Sample Road', pointAt(step, north: north));

WeekHours hoursAt(int index) {
  final hours = OperatingHours(
    firstMinute + index * minutesBetweenStops,
    lastMinute,
  );
  return WeekHours(hours, hours, hours);
}

ServicePattern patternOf(
  String service,
  List<String> codes, {
  int direction = 1,
  GeoPath? path,
}) => ServicePattern(
  service,
  direction,
  [
    for (var i = 0; i < codes.length; i++)
      RouteStop(codes[i], hours: hoursAt(i)),
  ],
  path: path,
);

const String stopA = '10001';
const String stopB = '10002';
const String stopC = '10003';
const String stopD = '10004';
const String stopE = '10005';
const String stopF = '10006';

const int _stepC = 2;
const int _stepD = 3;
const int _northF = 2;

/// Service 1 runs A to D, service 2 runs C to F going north from D.
TransitNetwork sampleNetwork() {
  final List<BusStop> stops = [
    stopAt(stopA, 0),
    stopAt(stopB, 1),
    stopAt(stopC, _stepC),
    stopAt(stopD, _stepD),
    stopAt(stopE, _stepD, north: 1),
    stopAt(stopF, _stepD, north: _northF),
  ];
  GeoPath path(List<String> codes) => GeoPath([
    for (final code in codes) stops.firstWhere((s) => s.code == code).location,
  ]);
  const List<String> one = [stopA, stopB, stopC, stopD];
  const List<String> back = [stopD, stopC, stopB, stopA];
  const List<String> two = [stopC, stopD, stopE, stopF];
  return TransitNetwork(
    stops,
    [
      patternOf('1', one, path: path(one)),
      patternOf('1', back, direction: _stepC, path: path(back)),
      patternOf('2', two, path: path(two)),
    ],
    frequencies: const {'1': Frequency('8-10', '10-12', '8-12', '12-15')},
  );
}

List<Place> samplePlaces() => [Place('Sample Mall', pointAt(_stepD, north: 1))];

const VehicleInfo doubleDecker = VehicleInfo(
  crowd: CrowdLevel.seatsAvailable,
  deck: DeckType.double,
  wheelchair: true,
);

Arrival arrivalIn(
  Duration wait, {
  String service = '1',
  GeoPoint? position,
  VehicleInfo vehicle = doubleDecker,
  bool monitored = true,
}) => Arrival(
  Trip(service, destinationCode: stopD),
  ArrivalTiming(monday.add(wait), monitored: monitored),
  vehicle: vehicle,
  position: position,
);

ArrivalBoard boardOf(
  String stopCode,
  List<Arrival> arrivals, {
  DateTime? at,
}) => ArrivalBoard(stopCode, arrivals, fetchedAt: at ?? monday);
