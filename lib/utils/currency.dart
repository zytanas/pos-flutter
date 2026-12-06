/// Formats an amount in centavos as pesos, e.g. 123450 → "₱1,234.50".
///
/// Written by hand so we don't need an extra package (like `intl`) just for
/// this one function.
String formatPeso(int centavos) {
  final sign = centavos < 0 ? '-' : '';
  return '$sign₱${formatAmount(centavos.abs())}';
}

/// Like [formatPeso] but drops ".00" from whole pesos: 3500 → "₱35",
/// 100000 → "₱1,000", 3550 → "₱35.50". For short labels like "Oat milk
/// +₱35" and quick bill buttons, never for totals.
String formatPesoCompact(int centavos) {
  final text = formatPeso(centavos);
  return centavos % 100 == 0 ? text.substring(0, text.length - 3) : text;
}

/// Like [formatPeso] but without the ₱ sign: 123450 → "1,234.50",
/// -2500 → "-25.00".
///
/// Used on receipts: most thermal printers can't print the ₱ character
/// (it isn't in their built-in character sets), so receipts show plain
/// amounts, as most Philippine receipts do.
String formatAmount(int centavos) {
  final sign = centavos < 0 ? '-' : '';
  final amount = centavos.abs();

  // Dart note: `~/` is integer division (divide and drop the remainder).
  // In JS you'd write Math.floor(amount / 100).
  final pesos = amount ~/ 100;
  final cents = amount % 100;

  // Add a comma every 3 digits: 1234567 → 1,234,567
  final pesosText = pesos.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => ',',
  );
  final centsText = cents.toString().padLeft(2, '0');

  // Dart note: `$name` and `${expression}` inside a string work like JS
  // template literals. `\$` would print a literal dollar sign.
  return '$sign$pesosText.$centsText';
}

/// What a peso amount text field accepts while typing: up to 7 digits
/// (₱9,999,999), optionally a dot, and up to 2 decimals. Empty is allowed so
/// the field can be cleared.
final RegExp pesoInputPattern = RegExp(r'^\d{0,7}(\.\d{0,2})?$');

/// Reads what the cashier typed (in pesos, e.g. "500" or "345.50") as
/// centavos (50000, 34550). Returns `null` if it isn't a valid amount yet,
/// like "" or ".".
///
/// This reads the digits directly instead of using `double.parse`, so
/// "0.29" becomes exactly 29 centavos, never 28.999...
int? parsePesoInput(String text) {
  final match = RegExp(r'^(\d*)(?:\.(\d{0,2}))?$').firstMatch(text.trim());
  if (match == null) {
    return null;
  }

  // Dart note: `group(1)` is the first `(...)` in the pattern, like
  // `match[1]` in JS. It can be null when that part didn't match, so
  // `?? ''` turns null into an empty string.
  final pesosText = match.group(1) ?? '';
  final centsText = match.group(2) ?? '';
  if (pesosText.isEmpty && centsText.isEmpty) {
    return null;
  }

  final pesos = pesosText.isEmpty ? 0 : int.parse(pesosText);
  // "5" after the dot means 50 centavos, so pad on the right: "5" → "50".
  final cents = int.parse(centsText.padRight(2, '0'));
  return pesos * 100 + cents;
}

/// The opposite of [parsePesoInput]: 34550 → "345.50". No ₱ sign or commas,
/// because it goes into a text field the cashier may keep editing.
String centavosToInput(int centavos) {
  final cents = (centavos % 100).toString().padLeft(2, '0');
  return '${centavos ~/ 100}.$cents';
}
