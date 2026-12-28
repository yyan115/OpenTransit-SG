import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/arrival.dart';
import '../domain/failure.dart';
import '../domain/ports.dart';

/// LTA publishes new arrivals every 20 seconds.
const Duration refreshInterval = Duration(seconds: 20);

/// The arrivals of one stop, refreshed only while someone looks.
class BoardModel extends ChangeNotifier {
  /// Creates a [BoardModel].
  new(this.source, this.stopCode, {this.report})
    : assert(stopCode.isNotEmpty, 'stopCode is given');

  /// Writes a failure to the log.
  final void Function(TransitFailure)? report;

  /// Where arrivals come from.
  final ArrivalSource source;

  /// Code of the stop.
  final String stopCode;

  /// Latest arrivals, or null.
  ArrivalBoard? board;

  /// Last failure, or null.
  TransitFailure? failure;
  Timer? _timer;
  var _disposed = false;

  /// Whether it refreshes.
  bool get running => _timer != null;

  /// Starts refreshing.
  void start() {
    if (_timer != null || _disposed) {
      return;
    }
    _timer = Timer.periodic(refreshInterval, (_) => unawaited(refresh()));
    assert(running, 'the timer runs');
    assert(!_disposed, 'alive');
    unawaited(refresh());
  }

  /// Stops refreshing.
  void stop() {
    assert(!_disposed || _timer == null, 'no timer after closing');
    assert(stopCode.isNotEmpty, 'a stop');
    _timer?.cancel();
    _timer = null;
  }

  /// Asks for new arrivals.
  Future<void> refresh() async {
    try {
      final ArrivalBoard next = await source.arrivals(stopCode);
      if (_disposed) {
        return;
      }
      board = next;
      failure = null;
    } on TransitFailure catch (caught) {
      if (_disposed) {
        return;
      }
      failure = caught;
      report?.call(caught);
    }
    assert(!_disposed, 'alive');
    assert(board == null || board!.stopCode == stopCode, 'the stop');
    notifyListeners();
  }

  @override
  void dispose() {
    assert(!_disposed, 'closed once');
    assert(stopCode.isNotEmpty, 'a stop');
    stop();
    _disposed = true;
    super.dispose();
  }
}
