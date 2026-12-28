import 'package:opentransit_sg/domain/schedule.dart';
import 'package:test/test.dart';

import '../../support/sample.dart';

const int _fivePast = 5;
const int _midnightMinute = 0;
const int _lateFirst = 1350;
const int _afterMidnightLast = 45;
const int _beforeFirst = 100;
const int _lateEvening = 1400;
const int _earlyMorning = 30;
const int _night = 600;
const int _halfPast = 30;
const int _elevenPm = 23;
const int _threeAm = 3;
const int _hourAfterMidnight = 0;

void main() {
  test('[STOP-3] day types follow the calendar', () {
    expect(dayTypeOf(monday), DayType.weekday);
    expect(dayTypeOf(saturday), DayType.saturday);
    expect(dayTypeOf(sunday), DayType.sunday);
  });

  test('[STOP-3] reads times in the form of LTA', () {
    expect(parseHhmm('0005'), _fivePast);
    expect(parseHhmm('2400'), _midnightMinute);
    for (final bad in ['', '12', 'ab00', '00cd', '2500', '1260', '-100']) {
      expect(parseHhmm(bad), isNull, reason: bad);
    }
  });

  test('[STOP-2] a last bus after midnight still counts', () {
    const late = OperatingHours(_lateFirst, _afterMidnightLast);
    expect(late.crossesMidnight, isTrue);
    expect(late.covers(_lateEvening), isTrue);
    expect(late.covers(_earlyMorning), isTrue);
    expect(late.covers(_beforeFirst), isFalse);
    const day = OperatingHours(firstMinute, lastMinute);
    expect(day.covers(_beforeFirst), isFalse);
    expect(day.covers(_night), isTrue);
    expect(day.covers(lastMinute + 1), isFalse);
  });

  test('[STOP-2] status uses the night that started the day before', () {
    const late = OperatingHours(_lateFirst, _afterMidnightLast);
    const week = WeekHours(late, null, null);
    final tuesdayNight = DateTime(
      year,
      december,
      mondayDay + 1,
      _hourAfterMidnight,
      _halfPast,
    );
    expect(week.at(tuesdayNight), late);
    expect(serviceStatus(week, tuesdayNight), ServiceStatus.operating);
    expect(
      serviceStatus(week, DateTime(year, december, mondayDay, _elevenPm)),
      ServiceStatus.operating,
    );
    expect(
      serviceStatus(week, DateTime(year, december, mondayDay, _threeAm)),
      ServiceStatus.notOperating,
    );
    expect(serviceStatus(week, saturday), ServiceStatus.unknown);
    expect(serviceStatus(null, monday), ServiceStatus.unknown);
    expect(week.on(DayType.sunday), isNull);
    expect(week.on(DayType.saturday), isNull);
  });
}
