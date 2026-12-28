import 'package:opentransit_sg/data/demo_source.dart';
import 'package:opentransit_sg/data/http_get.dart';
import 'package:opentransit_sg/data/lta_client.dart';
import 'package:opentransit_sg/domain/ports.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';
import '../support/lta_samples.dart';

const int _ok = 200;

Map<String, NoticeSource> _sources() => {
  'DemoSource': DemoSource(FakeNetwork()),
  'LtaClient': LtaClient(
    (uri, headers) => Future.syncValue(
      HttpReply(_ok, uri.path.contains('Train') ? trainNormal : floods),
    ),
    'key',
  ),
};

void main() {
  for (final MapEntry<String, NoticeSource> entry in _sources().entries) {
    test('[NOTICE-1] ${entry.key} gives titled notices', () async {
      expect(
        (await entry.value.notices()).every((n) => n.title.isNotEmpty),
        isTrue,
      );
    });
  }
}
