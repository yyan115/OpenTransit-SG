import 'package:opentransit_sg/domain/alert_request.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:opentransit_sg/domain/notice.dart';
import 'package:test/test.dart';

import '../../support/sample.dart';

const int _lead = 5;
const int _walk = 120;
const int _direction = 2;
const int _alight = 4;
const int _status = 503;

void main() {
  test('[ALERT-1] requests survive as text', () {
    final List<AlertRequest> all = [
      const ArrivalRequest(stopA, '10', _lead),
      const LeaveRequest(stopB, '2', _walk),
      const RideRequest('2', _direction, 1, _alight),
      const WidgetRequest(stopC),
    ];
    for (final request in all) {
      final AlertRequest? read = AlertRequest.decode(request.encode());
      expect(read.runtimeType, request.runtimeType);
      expect(read!.encode(), request.encode());
    }
  });

  test('[ALERT-1] strange requests are refused', () {
    for (final String bad in [
      'x',
      '[]',
      '{"type":"other"}',
      '{"type":"arrival","stop":1}',
      '{"type":"ride","service":"2","number":0,"extra":[1,2]}',
      '{"type":"ride","service":"2","number":1,"extra":[3,2]}',
      '{"type":"ride","service":"2","number":1,"extra":["a",2]}',
      '{"type":"ride","service":"2","number":1,"extra":[]}',
      ' ' * (maxRequestLength + 1),
    ]) {
      expect(AlertRequest.decode(bad), isNull, reason: bad);
    }
  });

  test('[DATA-2] each failure has a name', () {
    const List<TransitFailure> all = [
      NoConnection(),
      TimedOut(),
      ServerFailure(_status),
      KeyRejected(),
      KeyMissing(),
      MalformedData(),
    ];
    expect({for (final f in all) f.name}, hasLength(all.length));
  });

  test('[NOTICE-1] a notice keeps its parts', () {
    const notice = ServiceNotice(NoticeKind.train, 'NEL', 'x');
    expect(notice.title, 'NEL');
    expect(notice.message, 'x');
    expect(notice.kind, NoticeKind.train);
  });
}
