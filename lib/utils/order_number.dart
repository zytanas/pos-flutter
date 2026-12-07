/// Order numbers as shown in Sales history: 24 → "#0024".
///
/// Padded to 4 digits so the column lines up; bigger numbers simply get
/// longer ("#12345"). Receipts keep printing the plain number.
String formatOrderNumber(int id) => '#${id.toString().padLeft(4, '0')}';

/// Reads what the cashier typed in the search box as an order number:
/// "24", "0024" and "#0024" all give 24. Returns null if it isn't one
/// (e.g. a name like "Juan").
int? parseOrderNumber(String text) {
  var digits = text.trim();
  if (digits.startsWith('#')) digits = digits.substring(1).trim();
  if (digits.isEmpty || !RegExp(r'^[0-9]+$').hasMatch(digits)) return null;
  // Dart note: `int.tryParse` returns null instead of throwing when the
  // text isn't a number (or is too big).
  return int.tryParse(digits);
}
