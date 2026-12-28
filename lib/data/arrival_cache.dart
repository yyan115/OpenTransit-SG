import '../domain/arrival.dart';
import '../domain/ports.dart';

/// LTA updates arrivals every 20 seconds, so asking more often wastes requests.
const Duration minimumRefresh = Duration(seconds: 20);
const int _maxStops = 50;

/// Answers repeated requests from memory for 20 seconds.
class ArrivalCache implements ArrivalSource {
  /// Creates an [ArrivalCache].
  new(this._source, {this.clock = DateTime.now});

  final ArrivalSource _source;

  /// The current time.
  final Clock clock;
  final Map<String, ArrivalBoard> _boards = {};
  final Map<String, Future<ArrivalBoard>> _pending = {};

  @override
  Future<ArrivalBoard> arrivals(String stopCode) async {
    assert(_boards.length <= _maxStops, 'the cache is bounded');
    assert(stopCode.isNotEmpty, 'a stop code');
    final ArrivalBoard? saved = _boards[stopCode];
    if (saved != null && clock().difference(saved.fetchedAt) < minimumRefresh) {
      return saved;
    }
    return await (_pending[stopCode] ??= _fetch(stopCode));
  }

  Future<ArrivalBoard> _fetch(String stopCode) async {
    try {
      final ArrivalBoard board = await _source.arrivals(stopCode);
      if (_boards.length >= _maxStops) {
        _boards.clear();
      }
      _boards[stopCode] = board;
      assert(_boards.length <= _maxStops, 'the cache is bounded');
      assert(board.stopCode == stopCode, 'the asked stop');
      return board;
    } finally {
      final Future<ArrivalBoard>? finished = _pending.remove(stopCode);
      assert(finished != null, 'the request was pending');
    }
  }
}
