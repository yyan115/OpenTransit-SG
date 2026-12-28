import 'dart:math' as math;

import '../domain/arrival.dart';
import '../domain/failure.dart';
import '../domain/json.dart';
import '../domain/notice.dart';
import '../domain/ports.dart';
import 'http_get.dart';
import 'lta_parser.dart';

/// The only server the app talks to.
const String ltaHost = 'datamall2.mytransport.sg';
const String _basePath = '/ltaodataservice/';
const String _keyHeader = 'AccountKey';

/// Entries in one page of a list.
const int pageSize = 500;

/// Route pages are far fewer than this.
const int maxPages = 200;

/// Tries for one request.
const int maxAttempts = 3;

/// First wait before another try.
const Duration backoffBase = Duration(milliseconds: 400);
const int _ok = 200;
const int _unauthorised = 401;
const int _forbidden = 403;
const int _serverErrors = 500;

/// Waits for a time.
typedef Sleep = Future<void> Function(Duration duration);

Future<void> _realSleep(Duration duration) => Future<void>.delayed(duration);

/// Talks to LTA. Only GET requests, so each may be sent again.
class LtaClient implements ArrivalSource, NoticeSource {
  /// Creates a [LtaClient].
  new(
    this._get,
    this._key, {
    this.clock = DateTime.now,
    this.sleep = _realSleep,
    math.Random? random,
  }) : _random = random ?? math.Random();

  final HttpGet _get;
  final String _key;

  /// The current time.
  final Clock clock;

  /// Waits between tries.
  final Sleep sleep;
  final math.Random _random;

  @override
  Future<ArrivalBoard> arrivals(String stopCode) async {
    assert(stopCode.isNotEmpty, 'a stop code');
    final Json json = await _json('v3/BusArrival', {'BusStopCode': stopCode});
    final ArrivalBoard board = parseBoard(json, stopCode, clock());
    assert(board.stopCode == stopCode, 'the board of the stop');
    return board;
  }

  /// Every entry of a list that LTA sends in pages.
  Future<List<Json>> all(String path) async {
    assert(path.isNotEmpty, 'a path');
    final entries = <Json>[];
    for (var page = 0; page < maxPages; page++) {
      final Json json = await _json(path, {r'$skip': '${page * pageSize}'});
      final List<Json> batch = objectsOf(json['value']).toList();
      entries.addAll(batch);
      if (batch.length < pageSize) {
        return entries;
      }
    }
    assert(entries.length <= maxPages * pageSize, 'bounded');
    throw const MalformedData();
  }

  @override
  Future<List<ServiceNotice>> notices() async => [
    ...parseTrainNotices(await _json('TrainServiceAlerts')),
    ...parseFloodNotices(await _json('PubFloodAlerts'), clock()),
  ];

  Future<Json> _json(String path, [Map<String, String>? query]) async {
    if (_key.isEmpty) {
      throw const KeyMissing();
    }
    final uri = Uri.https(ltaHost, '$_basePath$path', query);
    final HttpReply reply = await _withRetries(uri);
    final Object? decoded = tryDecodeJson(reply.body);
    if (decoded is! Json) {
      throw const MalformedData();
    }
    assert(uri.host == ltaHost, 'LTA only');
    assert(reply.status == _ok, 'a good answer');
    return decoded;
  }

  Future<HttpReply> _withRetries(Uri uri) async {
    assert(uri.scheme == 'https', 'over TLS');
    final Map<String, String> headers = {
      _keyHeader: _key,
      'accept': 'application/json',
    };
    for (var attempt = 1; attempt < maxAttempts; attempt++) {
      try {
        return await _once(uri, headers);
      } on NoConnection {
        await _backOff(attempt);
      } on TimedOut {
        await _backOff(attempt);
      } on ServerFailure catch (failure) {
        if (failure.status < _serverErrors) {
          rethrow;
        }
        await _backOff(attempt);
      }
    }
    return await _once(uri, headers);
  }

  Future<HttpReply> _once(Uri uri, Map<String, String> headers) async {
    assert(uri.host == ltaHost, 'LTA only');
    assert(headers.containsKey(_keyHeader), 'with the key');
    final HttpReply reply = await _get(uri, headers);
    final int status = reply.status;
    if (status == _unauthorised || status == _forbidden) {
      throw const KeyRejected();
    }
    if (status != _ok) {
      throw ServerFailure(status);
    }
    return reply;
  }

  /// Exponential back off with full jitter.
  Future<void> _backOff(int attempt) {
    assert(attempt > 0, 'attempts count from one');
    final int ceiling = backoffBase.inMilliseconds * (1 << (attempt - 1));
    assert(ceiling >= backoffBase.inMilliseconds, 'the wait grows');
    return sleep(Duration(milliseconds: _random.nextInt(ceiling) + 1));
  }
}
