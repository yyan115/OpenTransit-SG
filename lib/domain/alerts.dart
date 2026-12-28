import 'arrival.dart';
import 'geo.dart';
import 'schedule.dart';
import 'transit.dart';

/// Walking pace.
const double walkingMetresPerSecond = 1.3;

/// Streets are longer than the straight line to a stop.
const double detourFactor = 1.3;

/// Time to spare when leaving.
const Duration leaveMargin = Duration(minutes: 1);

/// How long before the last bus the reminder comes.
const Duration lastBusNotice = Duration(minutes: 20);

/// Distance that counts as at a stop.
const double reachedStopMetres = 120;

/// Time to walk a straight line distance along streets.
Duration walkTime(double metres) {
  assert(metres >= 0, 'a distance');
  final int seconds = (metres * detourFactor / walkingMetresPerSecond).ceil();
  assert(seconds >= 0, 'walking takes time');
  return Duration(seconds: seconds);
}

/// The next bus of [service] that is due within [lead].
Arrival? busDue(
  ArrivalBoard board,
  String service,
  Duration lead,
  DateTime now,
) {
  assert(!lead.isNegative, 'a lead time');
  for (final Arrival arrival in board.ofService(service)) {
    final Duration wait = arrival.timing.eta.difference(now);
    if (wait.isNegative) {
      continue;
    }
    return wait <= lead ? arrival : null;
  }
  assert(service.isNotEmpty, 'a service number');
  return null;
}

/// The bus to leave for now, when walking [walk] to the stop.
Arrival? leaveFor(
  ArrivalBoard board,
  String service,
  Duration walk,
  DateTime now,
) {
  assert(!walk.isNegative, 'a walking time');
  for (final Arrival arrival in board.ofService(service)) {
    final Duration wait = arrival.timing.eta.difference(now);
    if (wait < walk) {
      continue;
    }
    return wait <= walk + leaveMargin ? arrival : null;
  }
  assert(service.isNotEmpty, 'a service number');
  return null;
}

/// When to remind about the last bus of tonight, if that is still ahead.
DateTime? lastBusReminder(WeekHours? week, DateTime now) {
  final OperatingHours? hours = week?.at(now);
  if (hours == null) {
    return null;
  }
  // The remainder is never negative, so a time after midnight counts forward.
  final int minutes = (hours.last - minuteOfDay(now)) % minutesPerDay;

  final DateTime last = DateTime(
    now.year,
    now.month,
    now.day,
    now.hour,
    now.minute,
  ).add(Duration(minutes: minutes));
  final DateTime reminder = last.subtract(lastBusNotice);
  assert(!last.isBefore(reminder), 'the reminder is early');
  assert(minutes < minutesPerDay, 'within a day');
  return reminder.isAfter(now) ? reminder : null;
}

/// How far a ride has come.
enum RideState {
  /// Not yet past the boarding stop.
  waiting,

  /// Between boarding and the stop before the end.
  riding,

  /// The next stop is the one to get off at.
  nextStop,

  /// At the stop to get off.
  arrived,
}

/// Follows a ride from the boarding stop to the stop to get off.
class RideTracker {
  /// Creates a [RideTracker].
  new(this.network, this.pattern, this.boardIndex, this.alightIndex)
    : assert(boardIndex >= 0, 'boardIndex is not negative'),
      assert(alightIndex > boardIndex, 'alightIndex is after boardIndex'),
      assert(alightIndex < pattern.stops.length, 'alightIndex is in range'),
      _index = boardIndex;

  /// Stops and routes.
  final TransitNetwork network;

  /// The pattern being ridden.
  final ServicePattern pattern;

  /// Position of the boarding stop.
  final int boardIndex;

  /// Position of the stop to get off.
  final int alightIndex;
  int _index;
  RideState _state = RideState.waiting;

  /// How far the ride has come.
  RideState get state => _state;

  /// Stops until the end of the ride.
  int get stopsLeft => alightIndex - _index;

  /// Code of the stop to get off.
  String get alightCode => pattern.stops[alightIndex].stopCode;

  /// Returns the new state when it changes, for one notification each.
  RideState? update(GeoPoint position) {
    _index = _reached(position);
    final RideState next = _stateAt(_index);
    assert(_index >= boardIndex, 'never before boarding');
    assert(_index <= alightIndex, 'never past the end');
    if (next.index <= _state.index) {
      return null;
    }
    _state = next;
    return next;
  }

  RideState _stateAt(int index) {
    assert(index >= boardIndex, 'never before boarding');
    assert(index <= alightIndex, 'never past the end');
    if (index >= alightIndex) {
      return RideState.arrived;
    }
    if (index == alightIndex - 1) {
      return index > boardIndex ? RideState.nextStop : _state;
    }
    return index > boardIndex ? RideState.riding : RideState.waiting;
  }

  /// The furthest stop up to the end that the rider is at.
  int _reached(GeoPoint position) {
    int reached = _index;
    for (int i = _index + 1; i <= alightIndex; i++) {
      final BusStop? stop = network.stops[pattern.stops[i].stopCode];
      if (stop == null) {
        continue;
      }
      if (distanceMetres(position, stop.location) <= reachedStopMetres) {
        reached = i;
      }
    }
    assert(reached >= _index, 'a ride only goes forward');
    assert(reached <= alightIndex, 'stops at the end');
    return reached;
  }
}
