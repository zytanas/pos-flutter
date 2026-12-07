import 'package:pos_flutter/utils/date_range.dart';
import 'package:pos_flutter/utils/date_time_format.dart';

/// The date choices above Sales history and the Activity log.
enum DatePreset {
  today('Today'),
  yesterday('Yesterday'),
  thisWeek('This week'),

  /// Days picked in a date range picker.
  custom('Custom');

  const DatePreset(this.label);

  final String label;
}

/// The chosen date filter: a preset, plus the picked days for Custom.
///
/// It stores the *choice* ("Today"), not the dates, so "Today" still means
/// today after midnight: the dates are worked out with [rangeAt] each time
/// the screen loads.
class DateFilter {
  final DatePreset preset;

  /// The picked days; only used when [preset] is custom.
  final DateRange? customRange;

  const DateFilter(this.preset, {this.customRange});

  static const DateFilter today = DateFilter(DatePreset.today);

  /// The dates this filter covers when it is [now].
  DateRange rangeAt(DateTime now) {
    return switch (preset) {
      DatePreset.today => DateRange.day(now),
      DatePreset.yesterday => DateRange.day(
        DateTime(now.year, now.month, now.day - 1),
      ),
      DatePreset.thisWeek => DateRange.week(now),
      DatePreset.custom => customRange ?? DateRange.day(now),
    };
  }

  /// "Today", "This week", or the dates for Custom ("Dec 1 – 7, 2026").
  String labelAt(DateTime now) {
    return preset == DatePreset.custom
        ? formatDateRange(rangeAt(now))
        : preset.label;
  }
}
