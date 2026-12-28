import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/countdown.dart';
import 'package:opentransit_sg/domain/search.dart';
import 'package:opentransit_sg/domain/transit.dart';
import 'package:test/test.dart';

import '../../support/sample.dart';

const double _radius = 450;
const int _two = 2;
const int _early = 5;
const int _amPeak = 7;
const int _pmPeak = 18;
const int _late = 22;
const int _five = 5;
const Duration _ninety = Duration(seconds: 90);
const Duration _thirty = Duration(seconds: 30);
const Duration _gone = Duration(minutes: -2);

void main() {
  final TransitNetwork network = sampleNetwork();

  test('[STOP-1] a network indexes patterns by stop and service', () {
    expect(network.patternsAt(stopE), hasLength(1));
    expect(network.patternsAt('99999'), isEmpty);
    expect(network.patternsOf('1'), hasLength(_two));
    expect(network.servicesAt(stopC), ['1', '2']);
    expect(network.patterns.first.destinationCode, stopD);
    expect(network.patterns.first.indexOf(stopE), notFound);
  });

  test('[STOP-3] the interval follows the periods of LTA', () {
    const often = Frequency('5-8', '8-12', '6-9', '10-15');
    String at(int hour) => often.at(DateTime(year, december, mondayDay, hour));
    expect(at(_early), often.pmOffPeak);
    expect(at(_amPeak), often.amPeak);
    expect(at(noon), often.amOffPeak);
    expect(at(_pmPeak), often.pmPeak);
    expect(at(_late), often.pmOffPeak);
  });

  test('[HOME-3] stops near a point come nearest first', () {
    final List<BusStop> near = network.stopsNear(pointAt(0), radius: _radius);
    expect([for (final s in near) s.code], [stopA, stopB]);
    expect(network.stopsNear(pointAt(0), limit: 1).single.code, stopA);
  });

  test('[SEARCH-1] service numbers sort as numbers', () {
    final services = <String>['10', 'NR1', '2', '10e', 'A', '2']
      ..sort(compareServices);
    expect(services, ['2', '2', '10', '10e', 'A', 'NR1']);
    expect(compareServices('3', 'B'), isNegative);
    expect(compareServices('B', '3'), isPositive);
  });

  test('[SEARCH-1] finds services, stops and places', () {
    final search = Search(network, samplePlaces());
    expect(search.find('  '), isEmpty);
    expect(search.find('1').first, isA<ServiceResult>());
    final List<SearchResult> road = search.find('road');
    expect(road, everyElement(isA<StopResult>()));
    expect(search.find('mall').single, isA<PlaceResult>());
    expect(search.find('zzz'), isEmpty);
    expect(Search(network).find(stopA).single, isA<StopResult>());
  });

  test('[STOP-1] a board sorts and filters arrivals', () {
    final ArrivalBoard board = boardOf(stopA, [
      arrivalIn(const Duration(minutes: _five)),
      arrivalIn(_ninety, service: '2'),
    ]);
    expect(board.arrivals.first.trip.service, '2');
    expect(board.ofService('1'), hasLength(1));
  });

  test('[STOP-1] minutes round down as LTA asks', () {
    expect(countdown(monday.add(_ninety), monday), isA<MinutesAway>());
    expect(
      (countdown(monday.add(_ninety), monday) as MinutesAway).minutes,
      1,
    );
    expect(countdown(monday.add(_thirty), monday), isA<Arriving>());
    expect(countdown(monday.subtract(_thirty), monday), isA<Arriving>());
    expect(countdown(monday.add(_gone), monday), isA<Departed>());
  });
}
