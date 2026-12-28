import 'package:intl/intl.dart';

import '../domain/arrival.dart';
import '../domain/countdown.dart';
import '../domain/failure.dart';
import '../l10n/app_localizations.dart';

/// Time left as text.
String countdownText(AppLocalizations text, Countdown value) => switch (value) {
  Arriving() => text.arriving,
  MinutesAway(:final minutes) => text.minutes(minutes),
  Departed() => '',
};

/// A failure as text.
String failureText(AppLocalizations text, TransitFailure failure) =>
    switch (failure) {
      NoConnection() => text.errorNoConnection,
      TimedOut() => text.errorTimedOut,
      ServerFailure() => text.errorServer,
      KeyRejected() => text.errorKeyRejected,
      KeyMissing() => text.errorKeyMissing,
      MalformedData() => text.errorData,
    };

/// Crowding as text, or null.
String? crowdText(AppLocalizations text, CrowdLevel level) => switch (level) {
  CrowdLevel.seatsAvailable => text.seats,
  CrowdLevel.standingAvailable => text.standing,
  CrowdLevel.limitedStanding => text.limited,
  CrowdLevel.unknown => null,
};

/// Bus kind as text, or null.
String? deckText(AppLocalizations text, DeckType deck) => switch (deck) {
  DeckType.single => text.singleDeck,
  DeckType.double => text.doubleDeck,
  DeckType.bendy => text.bendyBus,
  DeckType.unknown => null,
};

/// Clock time of a minute after midnight.
String clockText(int minute) {
  assert(minute >= 0, 'a minute of the day');
  final DateTime time = DateTime(_anyYear).add(Duration(minutes: minute));
  assert(time.year == _anyYear, 'within the day');
  return DateFormat.Hm().format(time);
}

const int _anyYear = 2000;

/// What a screen reader says for one bus.
String arrivalDescription(
  AppLocalizations text,
  Arrival arrival,
  Countdown value,
) {
  final List<String> parts = [
    countdownText(text, value),
    ?crowdText(text, arrival.vehicle.crowd),
    ?deckText(text, arrival.vehicle.deck),
    if (arrival.vehicle.wheelchair) text.wheelchair,
    if (!arrival.timing.monitored) text.scheduled,
  ];
  assert(parts.isNotEmpty, 'at least the time');
  assert(parts.length <= _descriptionParts, 'each fact once');
  return parts.join(', ');
}

const int _descriptionParts = 5;
