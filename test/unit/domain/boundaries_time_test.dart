import 'package:flutter_test/flutter_test.dart';
import 'package:opentransit_sg/domain/alerts.dart';
import 'package:opentransit_sg/domain/arrival.dart';
import 'package:opentransit_sg/domain/countdown.dart';
import 'package:opentransit_sg/domain/favourites.dart';
import 'package:opentransit_sg/domain/schedule.dart';
import 'package:opentransit_sg/domain/settings.dart';
import 'package:opentransit_sg/domain/transit.dart';

import '../../support/sample.dart';

const Frequency _intervals = Frequency('am', 'between', 'pm', 'night');

/// Hour, minute and the interval that runs then.
const List<(int, int, String)> _periods = [
  (6, 29, 'night'),
  (6, 30, 'am'),
  (8, 30, 'am'),
  (8, 31, 'between'),
  (16, 59, 'between'),
  (17, 0, 'pm'),
  (19, 0, 'pm'),
  (19, 1, 'night'),
];

/// Hour and the group of favourites that leads then.
const List<(int, FavouriteGroup)> _leading = [
  (11, FavouriteGroup.morning),
  (12, FavouriteGroup.always),
  (15, FavouriteGroup.always),
  (16, FavouriteGroup.evening),
];

/// From ten at night to half an hour past midnight, in minutes of the day.
const int _lateFirst = 1320;
const int _lateLast = 30;
const List<(int, bool)> _covered = [
  (1319, false),
  (1320, true),
  (30, true),
  (31, false),
];

const int _sameMinute = 600;
const int _otherMinute = 700;
const int _walk = 300;
const int _justInside = 360;
const int _justOutside = 361;
const Duration _departed = Duration(seconds: 60);
const Duration _stillThere = Duration(seconds: 59);
const Duration _hundredMetres = Duration(seconds: 100);
const double _metres = 100;

/// 23:10, twenty minutes before the last bus of the sample hours at 23:30.
const int _reminderHour = 23;
const int _reminderMinute = 10;
const int _overFull = 101;
const int _full = 100;
const int _many = 40;
const int _tooLong = 99;
const int _longest = 30;
const int _usual = 3;

DateTime _at(int hour, [int minute = 0]) =>
    DateTime(monday.year, monday.month, monday.day, hour, minute);

ArrivalBoard _boardAfter(Duration wait) => boardOf(stopA, [arrivalIn(wait)]);

void main() {
  test('[STOP-3] the interval changes at the edges of the peaks', () {
    for (final (hour, minute, interval) in _periods) {
      expect(
        _intervals.at(_at(hour, minute)),
        interval,
        reason: '$hour $minute',
      );
    }
  });

  test('[HOME-2] the leading group changes at noon and at four', () {
    for (final (hour, group) in _leading) {
      expect(Favourites.groupAt(_at(hour)), group, reason: '$hour');
    }
  });

  test('[STOP-2] hours that cross midnight cover both ends', () {
    const late = OperatingHours(_lateFirst, _lateLast);
    for (final (minute, covered) in _covered) {
      expect(late.covers(minute), covered, reason: '$minute');
    }
    const moment = OperatingHours(_sameMinute, _sameMinute);
    expect(moment.crossesMidnight, isFalse);
    expect(moment.covers(_sameMinute), isTrue);
    expect(moment.covers(_otherMinute), isFalse);
  });

  test('[STOP-2] the night of the day before runs after midnight', () {
    const late = OperatingHours(_lateFirst, _lateLast);
    const day = OperatingHours(_sameMinute, _otherMinute);
    const week = WeekHours(day, day, late);
    expect(week.at(_at(0, _lateLast)), late);
    expect(week.at(_at(0, _lateLast + 1)), day);
    expect(
      serviceStatus(week, _at(0, _lateLast)),
      ServiceStatus.operating,
    );
  });

  test('[STOP-3] a time with a minus sign is no time', () {
    expect(parseHhmm('12-1'), isNull);
  });

  test('[STOP-1] a bus has left a minute after its time', () {
    expect(countdown(monday.subtract(_departed), monday), isA<Departed>());
    expect(countdown(monday.subtract(_stillThere), monday), isA<Arriving>());
  });

  test('[ALERT-2] a bus is left for up to a minute before the walk', () {
    const walk = Duration(seconds: _walk);
    Arrival? due(int wait) =>
        leaveFor(_boardAfter(Duration(seconds: wait)), '1', walk, monday);
    expect(due(_walk - 1), isNull);
    expect(due(_walk), isNotNull);
    expect(due(_justInside), isNotNull);
    expect(due(_justOutside), isNull);
  });

  test('[ALERT-2] walking takes a second for each metre', () {
    expect(walkTime(_metres), _hundredMetres);
  });

  test('[ALERT-3] the reminder comes twenty minutes before the last bus', () {
    expect(
      lastBusReminder(hoursAt(0), monday),
      _at(_reminderHour, _reminderMinute),
    );
    const late = OperatingHours(_lateFirst, _lateLast);
    const week = WeekHours(late, late, late);
    expect(
      lastBusReminder(week, _at(_reminderHour)),
      _at(0, _reminderMinute).add(const Duration(days: 1)),
    );
  });

  test('[HOME-1] a hundred favourites are kept and no more', () {
    var favourites = Favourites();
    for (var i = 0; i < _overFull; i++) {
      favourites = favourites.put(Favourite('$i'));
    }
    expect(favourites.entries.length, _full);
  });

  test('[HOME-2] favourites of one group keep their order', () {
    var favourites = Favourites();
    for (var i = 0; i < _many; i++) {
      favourites = favourites.put(Favourite('$i'));
    }
    expect(
      [
        for (final f in favourites.orderedAt(monday)) f.stopCode,
      ],
      [for (var i = 0; i < _many; i++) '$i'],
    );
  });

  test('[HOME-1] removing a stop keeps the others', () {
    final two = Favourites([
      const Favourite(stopA),
      const Favourite(stopB),
    ]);
    expect(two.remove(stopA).entries.single.stopCode, stopB);
  });

  test('[EXTRA-3] the lead time is three minutes and thirty at most', () {
    expect(const AppSettings().leadMinutes, _usual);
    expect(_tooLong, greaterThan(_longest));
    expect(maxLeadMinutes, _longest);
  });

  test('[STOP-1] a time counts as tracked unless it says otherwise', () {
    expect(ArrivalTiming(monday).monitored, isTrue);
  });
}
