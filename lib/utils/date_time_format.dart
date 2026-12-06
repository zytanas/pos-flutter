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
