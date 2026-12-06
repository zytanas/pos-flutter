/// Formats an amount in centavos as pesos, e.g. 123450 → "₱1,234.50".
///
/// Written by hand so we don't need an extra package (like `intl`) just for
/// this one function.
String formatPeso(int centavos) {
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
  return '$sign₱$pesosText.$centsText';
}
