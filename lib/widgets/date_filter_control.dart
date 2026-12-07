import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/date_filter.dart';
import 'package:pos_flutter/utils/date_range.dart';
import 'package:pos_flutter/widgets/segmented_control.dart';

/// [Today | Yesterday | This week | Custom], used by Sales history and the
/// Activity log.
///
/// Tapping Custom opens Flutter's date range picker; [onChanged] is called
/// with the picked days, or not at all if the picker is cancelled (the old
/// choice stays). Tapping Custom again re-opens the picker.
class DateFilterControl extends StatelessWidget {
  final DateFilter value;
  final ValueChanged<DateFilter> onChanged;

  /// Today's date, for the picker's last day (from the database clock, so
  /// tests can choose it).
  final DateTime now;

  const DateFilterControl({
    super.key,
    required this.value,
    required this.onChanged,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    return SegmentedControl<DatePreset>(
      segments: [
        for (final preset in DatePreset.values)
          Segment(value: preset, label: preset.label),
      ],
      selected: value.preset,
      onChanged: (preset) {
        if (preset == DatePreset.custom) {
          _pickCustomRange(context);
        } else if (preset != value.preset) {
          onChanged(DateFilter(preset));
        }
      },
    );
  }

  Future<void> _pickCustomRange(BuildContext context) async {
    final today = startOfDay(now);
    final current = value.customRange;
    // Flutter note: showDateRangePicker is Flutter's built-in calendar
    // dialog. `await` waits until it closes; it gives null on Cancel.
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: today,
      currentDate: today,
      initialDateRange: current == null
          ? DateTimeRange(start: today, end: today)
          : DateTimeRange(start: current.from, end: current.lastDay),
      helpText: 'Choose dates',
      saveText: 'Show',
    );
    if (picked == null) return;
    onChanged(
      DateFilter(
        DatePreset.custom,
        customRange: DateRange.days(picked.start, picked.end),
      ),
    );
  }
}
