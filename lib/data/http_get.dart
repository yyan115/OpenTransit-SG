import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../domain/failure.dart';

/// Larger answers than this are refused.
const int maxAnswerBytes = 8 * _bytesPerMegabyte;
const int _bytesPerMegabyte = 1048576;

/// Longest wait for an answer.
const Duration requestTimeout = Duration(seconds: 10);

/// The status and text of an answer.
class HttpReply {
  /// Creates a [HttpReply].
  const new(this.status, this.body) : assert(status > 0, 'status is positive');

  /// HTTP status.
  final int status;

  /// Text of the answer.
  final String body;
}

/// Sends one GET request.
typedef HttpGet = Future<HttpReply> Function(
  Uri uri,
  Map<String, String> headers,
);

/// One GET request over TLS with a time limit and a size limit.
Future<HttpReply> httpsGet(Uri uri, Map<String, String> headers) async {
  assert(headers.keys.every((k) => k.isNotEmpty), 'named headers');
  assert(uri.host.isNotEmpty, 'an address');
  if (uri.scheme != 'https') {
    throw const NoConnection();
  }
  final client = HttpClient()..connectionTimeout = requestTimeout;
  try {
    return await _send(client, uri, headers).timeout(requestTimeout);
  } on TimeoutException {
    throw const TimedOut();
  } on SocketException {
    throw const NoConnection();
  } on HttpException {
    throw const NoConnection();
  } on TlsException {
    throw const NoConnection();
  } finally {
    client.close(force: true);
  }
}

Future<HttpReply> _send(
  HttpClient client,
  Uri uri,
  Map<String, String> headers,
) async {
  final HttpClientRequest request = await client.getUrl(uri);
  request.followRedirects = false;
  headers.forEach(request.headers.set);
  final HttpClientResponse response = await request.close();
  final bytes = BytesBuilder();
  await for (final chunk in response) {
    bytes.add(chunk);
    if (bytes.length > maxAnswerBytes) {
      throw const MalformedData();
    }
  }
  assert(bytes.length <= maxAnswerBytes, 'within the limit');
  assert(response.statusCode > 0, 'a status');
  return HttpReply(
    response.statusCode,
    utf8.decode(bytes.takeBytes(), allowMalformed: true),
  );
}
