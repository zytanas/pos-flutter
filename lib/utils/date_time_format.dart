import 'package:pos_flutter/utils/date_range.dart';

/// Short month names, spelled out so there's no mix-up between 06/12 and
/// 12/06. Shared by the screens and the receipt. `month` is 1–12 and list
/// positions are 0–11, so use `monthNames[date.month - 1]`.
const List<String> monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Time for the screen, e.g. "10:42 AM" or "1:05 PM".
///
/// Receipts use their own format (formatReceiptDateTime in
/// receipt_formatter.dart); this one is shorter, for the UI.
String formatTime(DateTime dateTime) {
  // 0:xx is 12 AM, 12:xx is 12 PM, 13:xx is 1 PM.
  final hour12 = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
  final minutes = dateTime.minute.toString().padLeft(2, '0');
  final amPm = dateTime.hour < 12 ? 'AM' : 'PM';
  return '$hour12:$minutes $amPm';
}

/// Date for the screen, e.g. "Dec 6, 2026".
String formatDate(DateTime date) =>
    '${monthNames[date.month - 1]} ${date.day}, ${date.year}';

/// A date range for the screen: "Dec 6, 2026" for one day,
/// "Dec 1 – 7, 2026" within a month, "Nov 28 – Dec 4, 2026" across months,
/// "Dec 29, 2026 – Jan 4, 2027" across years.
String formatDateRange(DateRange range) {
  final first = range.from;
  final last = range.lastDay;
  if (range.isSingleDay) return formatDate(first);
  if (first.year != last.year) {
    return '${formatDate(first)} – ${formatDate(last)}';
  }
  final firstMonth = monthNames[first.month - 1];
  final lastMonth = monthNames[last.month - 1];
  if (first.month == last.month) {
    return '$firstMonth ${first.day} – ${last.day}, ${last.year}';
  }
  return '$firstMonth ${first.day} – $lastMonth ${last.day}, ${last.year}';
}
