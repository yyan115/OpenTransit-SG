import 'dart:async';
import 'dart:io';

/// Stands in for the HTTP client of Dart, so no test opens a connection.
class FakeHttp extends HttpOverrides {
  new({
    this.status = HttpStatus.ok,
    this.chunks = const [],
    this.error,
    this.silent = false,
  });

  /// Whether the server never answers.
  final bool silent;

  final int status;
  final List<List<int>> chunks;
  final Exception? error;
  final Map<String, String> sent = {};
  Uri? asked;
  bool closed = false;
  bool followsRedirects = true;

  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client(this);
}

class _Client implements HttpClient {
  new(this.owner);

  final FakeHttp owner;

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    owner.asked = url;
    final Exception? error = owner.error;
    if (error != null) {
      throw error;
    }
    if (owner.silent) {
      return await Completer<HttpClientRequest>().future;
    }
    return _Request(owner);
  }

  @override
  void close({bool force = false}) => owner.closed = true;

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

class _Headers implements HttpHeaders {
  new(this.sent);

  final Map<String, String> sent;

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    sent[name] = '$value';
  }

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

class _Request implements HttpClientRequest {
  new(this.owner);

  final FakeHttp owner;

  @override
  bool get followRedirects => owner.followsRedirects;

  @override
  set followRedirects(bool value) => owner.followsRedirects = value;

  @override
  HttpHeaders get headers => _Headers(owner.sent);

  @override
  Future<HttpClientResponse> close() async => _Response(owner);

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  new(this.owner);

  final FakeHttp owner;

  @override
  int get statusCode => owner.status;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.fromIterable(owner.chunks).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}
