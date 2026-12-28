import 'package:opentransit_sg/data/bundled_network.dart';
import 'package:opentransit_sg/data/network_repository.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';
import '../support/lta_samples.dart';

Map<String, NetworkSource> _sources() => {
  'NetworkRepository': NetworkRepository(
    () => Future.syncValue(parseBundle(bundle)),
    MemoryStore(),
  ),
  'FakeNetwork': FakeNetwork(),
};

void main() {
  for (final MapEntry<String, NetworkSource> entry in _sources().entries) {
    test('[DATA-3] ${entry.key} gives stops, routes and a date', () async {
      expect((await entry.value.network()).patterns, isNotEmpty);
      expect((await entry.value.network()).stops, isNotEmpty);
      expect(await entry.value.places(), isNotEmpty);
      expect(await entry.value.mapDataDate(), isNotEmpty);
    });
  }
}
