import 'package:material_ui/material_ui.dart';

/// All colors used in the app, in one place so the app can be restyled later.
///
/// Dart note: `static const` means the value belongs to the class itself
/// (like a static property on a JS class) and is fixed at compile time.
/// You use it as `AppColors.primary`, without creating an AppColors object.
class AppColors {
  // A private constructor (the leading underscore makes it private to this
  // file), so nobody can write `AppColors()` by accident.
  AppColors._();

  // Brand
  static const Color primary = Color(0xFF4E342E); // dark coffee brown
  static const Color onPrimary = Color(0xFFFFFFFF);

  // Big "Charge" button: green reads as "go / money in".
  static const Color charge = Color(0xFF1B5E20);
  static const Color onCharge = Color(0xFFFFFFFF);

  // Destructive actions (remove, clear), and "not enough cash".
  static const Color danger = Color(0xFFB71C1C);

  // Change due and "order complete": good news, money is settled.
  static const Color success = Color(0xFF1B5E20);

  // Surfaces
  static const Color background = Color(0xFFF3EEE8); // warm off-white
  static const Color surface = Color(0xFFFFFFFF); // tiles, cart panel
  static const Color border = Color(0xFFD7CCC8);

  // Text (high contrast for readability at arm's length)
  static const Color textPrimary = Color(0xFF1C1614);
  static const Color textSecondary = Color(0xFF5D524D);

  // Small "x2" badge on a menu tile that is already in the cart.
  static const Color badge = Color(0xFFE65100);
  static const Color onBadge = Color(0xFFFFFFFF);

  // On-screen number keypad: white digit keys, tinted keys for ⌫ and Clear
  // so they're easy to tell apart from the digits at a glance.
  static const Color keypadKey = Color(0xFFFFFFFF);
  static const Color keypadActionKey = Color(0xFFEFEBE9);

  // Receipt preview: off-white "thermal paper" with near-black print.
  static const Color receiptPaper = Color(0xFFFFFDF6);
  static const Color receiptInk = Color(0xFF222222);
}
