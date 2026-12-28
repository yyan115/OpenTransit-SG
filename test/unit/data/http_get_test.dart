import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:opentransit_sg/data/http_get.dart';
import 'package:opentransit_sg/domain/failure.dart';
import 'package:test/test.dart';

import '../../support/fake_http.dart';

const int _ok = 200;
const int _half = 2;
final Uri _uri = Uri.parse('https://example.org/data');

Future<HttpReply> _get(FakeHttp http, [Uri? uri]) => HttpOverrides.runZoned(
  () => httpsGet(uri ?? _uri, const {'a': 'b'}),
  createHttpClient: http.createHttpClient,
);

void main() {
  test('[PRIV-1] sends the headers over TLS only', () async {
    final http = FakeHttp(chunks: [utf8.encode('{}')]);
    final HttpReply reply = await _get(http);
    expect(reply.status, _ok);
    expect(reply.body, '{}');
    expect(http.sent['a'], 'b');
    expect(http.closed, isTrue);
    await expectLater(
      _get(http, Uri.parse('http://example.org')),
      throwsA(isA<NoConnection>()),
    );
  });

  test('[DATA-2] an oversized answer is refused', () async {
    final List<int> half = List.filled(maxAnswerBytes ~/ _half + 1, 0);
    await expectLater(
      _get(FakeHttp(chunks: [half, half])),
      throwsA(isA<MalformedData>()),
    );
  });

  test('[DATA-2] network failures are named', () async {
    for (final (error, matcher) in [
      (const SocketException('x'), isA<NoConnection>()),
      (const HttpException('x'), isA<NoConnection>()),
      (const TlsException('x'), isA<NoConnection>()),
      (TimeoutException('x'), isA<TimedOut>()),
    ]) {
      await expectLater(_get(FakeHttp(error: error)), throwsA(matcher));
    }
  });
}
