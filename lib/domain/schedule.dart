/// The three timetables of LTA.
enum DayType {
  /// Monday to Friday.
  weekday,

  /// Saturday.
  saturday,

  /// Sunday.
  sunday,
}

/// Minutes in an hour.
const int minutesPerHour = 60;

/// Minutes in a day.
const int minutesPerDay = 1440;
const int _hoursPerDay = 24;
const int _hhmmLength = 4;
const int _hourDigits = 2;

/// Public holidays follow the calendar day because LTA publishes no list.
DayType dayTypeOf(DateTime date) => switch (date.weekday) {
  DateTime.saturday => DayType.saturday,
  DateTime.sunday => DayType.sunday,
  _ => DayType.weekday,
};

/// Minutes after midnight.
int minuteOfDay(DateTime time) => time.hour * minutesPerHour + time.minute;

/// Minutes after midnight from text such as "2352".
int? parseHhmm(String text) {
  if (text.length != _hhmmLength) {
    return null;
  }

  final int? hours = int.tryParse(text.substring(0, _hourDigits));

  final int? minutes = int.tryParse(text.substring(_hourDigits));
  if (hours == null || minutes == null) {
    return null;
  }
  if (hours < 0 || hours > _hoursPerDay) {
    return null;
  }
  if (minutes < 0 || minutes >= minutesPerHour) {
    return null;
  }
  final int total = (hours % _hoursPerDay) * minutesPerHour + minutes;
  assert(total >= 0, 'after midnight');
  assert(total < minutesPerDay, 'within a day');
  return total;
}

/// First and last bus of a day. The last bus can run after midnight.
class OperatingHours {
  /// Creates an [OperatingHours].
  const new(this.first, this.last)
    : assert(first >= 0 && first < minutesPerDay, 'first is in range'),
      assert(last >= 0 && last < minutesPerDay, 'last is in range');

  /// Minute of the first bus.
  final int first;

  /// Minute of the last bus.
  final int last;

  /// Whether the last bus runs after midnight.
  bool get crossesMidnight => last < first;

  /// Whether buses run at a minute.
  bool covers(int minute) {
    assert(minute >= 0, 'a minute of the day');
    assert(minute < minutesPerDay, 'a minute of the day');
    if (crossesMidnight) {
      return minute >= first || minute <= last;
    }
    return minute >= first && minute <= last;
  }
}

/// The timetable of one stop for one pattern.
class WeekHours {
  /// Creates a [WeekHours].
  const new(this.weekday, this.saturday, this.sunday);

  /// Hours on weekdays.
  final OperatingHours? weekday;

  /// Hours on Saturday.
  final OperatingHours? saturday;

  /// Hours on Sunday.
  final OperatingHours? sunday;

  /// Hours of a day type.
  OperatingHours? on(DayType day) => switch (day) {
    DayType.weekday => weekday,
    DayType.saturday => saturday,
    DayType.sunday => sunday,
  };

  /// The hours that apply at [time], including a night that started yesterday.
  OperatingHours? at(DateTime time) {
    final OperatingHours? yesterday = on(
      dayTypeOf(time.subtract(const Duration(days: 1))),
    );
    final bool spillsOver =
        yesterday != null &&
        yesterday.crossesMidnight &&
        minuteOfDay(time) <= yesterday.last;
    assert(minuteOfDay(time) < minutesPerDay, 'a minute of the day');
    assert(!spillsOver || yesterday.crossesMidnight, 'spill needs a night');
    return spillsOver ? yesterday : on(dayTypeOf(time));
  }
}

/// Whether a service runs at a time.
enum ServiceStatus {
  /// Between the first and the last bus.
  operating,

  /// Before the first or after the last bus.
  notOperating,

  /// No timetable is known.
  unknown,
}

/// What LTA asks apps to say when there is no arrival data.
ServiceStatus serviceStatus(WeekHours? week, DateTime time) {
  assert(week == null || week.at(time) == week.at(time), 'stable');
  assert(minuteOfDay(time) < minutesPerDay, 'a minute of the day');
  final OperatingHours? hours = week?.at(time);
  if (hours == null) {
    return ServiceStatus.unknown;
  }
  return hours.covers(minuteOfDay(time))
      ? ServiceStatus.operating
      : ServiceStatus.notOperating;
}
