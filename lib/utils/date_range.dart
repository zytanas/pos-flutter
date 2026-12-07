/// A span of time from [from] (included) up to [to] (NOT included).
///
/// "Today" is today 00:00 up to tomorrow 00:00, so a sale at 11:59 PM is
/// in it and one at midnight is not. Using "up to, not including" means
/// ranges never overlap and never leave a gap between them.
///
/// All times are the tablet's local time (Philippine time).
class DateRange {
  final DateTime from;
  final DateTime to;

  const DateRange(this.from, this.to);

  /// The whole calendar day that [day] falls on.
  ///
  /// Dart note: `DateTime(year, month, day + 1)` rolls over correctly:
  /// Dec 31 + 1 becomes Jan 1 of the next year.
  factory DateRange.day(DateTime day) {
    final start = startOfDay(day);
    return DateRange(start, DateTime(start.year, start.month, start.day + 1));
  }

  /// Whole days from [first] through [last], both included (what a date
  /// picker gives: "Dec 1 – Dec 7").
  factory DateRange.days(DateTime first, DateTime last) {
    final end = startOfDay(last);
    return DateRange(
      startOfDay(first),
      DateTime(end.year, end.month, end.day + 1),
    );
  }

  /// The week (Monday to Sunday) that [day] falls in.
  factory DateRange.week(DateTime day) {
    // Dart note: `weekday` is 1 for Monday ... 7 for Sunday.
    final monday = DateTime(day.year, day.month, day.day - (day.weekday - 1));
    return DateRange(
      monday,
      DateTime(monday.year, monday.month, monday.day + 7),
    );
  }

  /// The last day in the range (for labels like "Dec 1 – Dec 7").
  DateTime get lastDay => DateTime(to.year, to.month, to.day - 1);

  /// Whether the range is exactly one calendar day.
  bool get isSingleDay => startOfDay(lastDay) == from;

  bool contains(DateTime time) => !time.isBefore(from) && time.isBefore(to);

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);

  @override
  String toString() => 'DateRange($from – $to)';
}

/// Midnight at the start of [time]'s day.
DateTime startOfDay(DateTime time) => DateTime(time.year, time.month, time.day);
