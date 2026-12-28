import 'package:opentransit_sg/data/arrival_cache.dart';
import 'package:opentransit_sg/data/demo_source.dart';
import 'package:opentransit_sg/data/http_get.dart';
import 'package:opentransit_sg/data/lta_client.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';
import '../support/lta_samples.dart';
import '../support/sample.dart';

const int _ok = 200;

/// What every source of arrivals has to do.
Map<String, ArrivalSource> _sources() => {
  'ArrivalCache': ArrivalCache(FakeArrivals(), clock: fixedClock),
  'DemoSource': DemoSource(FakeNetwork(), clock: fixedClock),
  'LtaClient': LtaClient(
    (uri, headers) => Future.syncValue(const HttpReply(_ok, busArrivalSample)),
    'key',
  ),
};

void main() {
  for (final MapEntry<String, ArrivalSource> entry in _sources().entries) {
    test('[STOP-1] ${entry.key} answers for the asked stop', () async {
      final ArrivalBoard board = await entry.value.arrivals(stopA);
      expect(board.stopCode, stopA);
      expect(board.arrivals.every((a) => a.trip.service.isNotEmpty), isTrue);
      final List<DateTime> times = [
        for (final Arrival a in board.arrivals) a.timing.eta,
      ];
      expect(times, [...times]..sort());
    });
  }
}
