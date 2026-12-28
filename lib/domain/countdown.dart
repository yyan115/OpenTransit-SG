/// What a passenger reads for an arrival time.
sealed class Countdown {
  /// Creates a [Countdown].
  const new();
}

/// Less than a minute away.
class Arriving extends Countdown {
  /// Creates an [Arriving].
  const new();
}

/// Some whole minutes away.
class MinutesAway extends Countdown {
  /// Creates a [MinutesAway].
  const new(this.minutes) : assert(minutes > 0, 'minutes is positive');

  /// Whole minutes.
  final int minutes;
}

/// The time passed long enough ago that the bus has left.
class Departed extends Countdown {
  /// Creates a [Departed].
  const new();
}

/// When a passed time counts as gone.
const Duration departedAfter = Duration(minutes: 1);

/// Minutes are rounded down, as the LTA guide asks.
Countdown countdown(DateTime eta, DateTime now) {
  final Duration wait = eta.difference(now);
  if (wait <= -departedAfter) {
    return const Departed();
  }

  final int minutes = wait.inMinutes;
  assert(wait.isNegative || minutes >= 0, 'a wait ahead is not negative');
  assert(minutes <= wait.inSeconds || wait.isNegative, 'rounded down');
  return minutes < 1 ? const Arriving() : MinutesAway(minutes);
}
