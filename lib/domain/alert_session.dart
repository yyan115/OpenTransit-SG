import 'alert_request.dart';
import 'alerts.dart';
import 'arrival.dart';
import 'failure.dart';
import 'geo.dart';
import 'ports.dart';

/// An alert gives up after this many checks, one hour of bus checks.
const int maxBusChecks = 180;

/// Time between bus checks.
const Duration busCheckEvery = Duration(seconds: 20);

/// Three hours of ride checks.
const int maxRideChecks = 1080;

/// Time between ride checks.
const Duration rideCheckEvery = Duration(seconds: 10);

/// Waits for a time.
typedef Pause = Future<void> Function(Duration duration);

/// Waits with a timer.
Future<void> pause(Duration duration) => Future<void>.delayed(duration);

/// Something an alert has to tell.
sealed class BusEvent {
  /// Creates a [BusEvent].
  const new();
}

/// The next bus while the alert waits.
class Watching extends BusEvent {
  /// Creates a [Watching].
  const new(this.next);

  /// The next bus, or null.
  final Arrival? next;
}

/// The wanted bus is close.
class BusNear extends BusEvent {
  /// Creates a [BusNear].
  const new(this.arrival);

  /// The bus.
  final Arrival arrival;
}

/// Time to walk to the stop.
class LeaveNow extends BusEvent {
  /// Creates a [LeaveNow].
  const new(this.arrival);

  /// The bus.
  final Arrival arrival;
}

/// The alert waited too long for a bus.
class BusGaveUp extends BusEvent {
  /// Creates a [BusGaveUp].
  const new();
}

/// Something a ride alert has to tell.
sealed class RideEvent {
  /// Creates a [RideEvent].
  const new();
}

/// A ride in progress.
class Riding extends RideEvent {
  /// Creates a [Riding].
  const new(this.stopsLeft)
    : assert(stopsLeft >= 0, 'stopsLeft is not negative');

  /// Stops until the end of the ride.
  final int stopsLeft;
}

/// Get off at the next stop.
class NextStopIsYours extends RideEvent {
  /// Creates a [NextStopIsYours].
  const new();
}

/// The stop to get off is here.
class Arrived extends RideEvent {
  /// Creates an [Arrived].
  const new();
}

/// The ride alert waited too long.
class RideGaveUp extends RideEvent {
  /// Creates a [RideGaveUp].
  const new();
}

/// Checks the arrivals until the wanted bus is near or it is time to leave.
class BusWatch {
  /// Creates a [BusWatch].
  const new(this.source, {this.clock = DateTime.now, this.wait = pause});

  /// Where arrivals come from.
  final ArrivalSource source;

  /// The current time.
  final Clock clock;

  /// Waits between checks.
  final Pause wait;

  /// Waits until the bus is near.
  Stream<BusEvent> near(ArrivalRequest request) => _watch(
    request.stopCode,
    request.service,
    (board) {
      final Arrival? bus = busDue(
        board,
        request.service,
        Duration(minutes: request.leadMinutes),
        clock(),
      );
      return bus == null ? null : BusNear(bus);
    },
  );

  /// Waits until it is time to leave.
  Stream<BusEvent> leave(LeaveRequest request) => _watch(
    request.stopCode,
    request.service,
    (board) {
      final Arrival? bus = leaveFor(
        board,
        request.service,
        Duration(seconds: request.walkSeconds),
        clock(),
      );
      return bus == null ? null : LeaveNow(bus);
    },
  );

  Stream<BusEvent> _watch(
    String stopCode,
    String service,
    BusEvent? Function(ArrivalBoard) due,
  ) async* {
    assert(stopCode.isNotEmpty, 'a stop');
    assert(service.isNotEmpty, 'a service');
    for (var check = 0; check < maxBusChecks; check++) {
      try {
        final ArrivalBoard board = await source.arrivals(stopCode);
        final BusEvent? event = due(board);
        if (event != null) {
          yield event;
          return;
        }
        yield Watching(board.ofService(service).firstOrNull);
      } on TransitFailure {
        yield const Watching(null);
      }
      await wait(busCheckEvery);
    }
    yield const BusGaveUp();
  }
}

/// Follows the phone along the ride and says when to get off.
class RideWatch {
  /// Creates a [RideWatch].
  const new(this.tracker, this.location, {this.wait = pause});

  /// Position along the ride.
  final RideTracker tracker;

  /// Position of the phone.
  final LocationPort location;

  /// Waits between checks.
  final Pause wait;

  /// Reports progress until the end of the ride.
  Stream<RideEvent> follow() async* {
    assert(tracker.stopsLeft > 0, 'a ride ahead');
    assert(tracker.state == RideState.waiting, 'not started');
    for (var check = 0; check < maxRideChecks; check++) {
      final GeoPoint? here = await location.current();
      final RideState? state = here == null ? null : tracker.update(here);
      switch (state) {
        case RideState.arrived:
          yield const Arrived();
          return;
        case RideState.nextStop:
          yield const NextStopIsYours();
        case RideState.waiting || RideState.riding || null:
          yield Riding(tracker.stopsLeft);
      }
      await wait(rideCheckEvery);
    }
    yield const RideGaveUp();
  }
}
