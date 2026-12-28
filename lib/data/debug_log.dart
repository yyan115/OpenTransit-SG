import '../domain/ports.dart';

/// File of the local log.
const String logName = 'log.txt';

/// The log keeps this many lines.
const int maxLogLines = 200;

/// A local record of failures. It holds names of failures and times only,
/// never stops, places or positions.
class DebugLog {
  /// Creates a [DebugLog].
  new(this._store, {this.clock = DateTime.now});

  final DocumentStore _store;

  /// The current time.
  final Clock clock;
  Future<void> _last = Future<void>.value();

  /// Adds one line.
  Future<void> add(String event) {
    assert(event.isNotEmpty, 'an event');
    assert(!event.contains('\n'), 'one line');
    return _last = _last.then((_) => _append(event));
  }

  Future<void> _append(String event) async {
    final String old = await read();
    final List<String> lines = [
      ...old.split('\n').where((line) => line.isNotEmpty),
      '${clock().toUtc().toIso8601String()} $event',
    ];
    final List<String> kept = lines.length > maxLogLines
        ? lines.sublist(lines.length - maxLogLines)
        : lines;
    assert(kept.length <= maxLogLines, 'the log is bounded');
    assert(kept.isNotEmpty, 'the new line is kept');
    await _store.write(logName, kept.join('\n'));
  }

  /// The stored lines.
  Future<String> read() async => await _store.read(logName) ?? '';
}
