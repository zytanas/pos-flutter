import 'package:material_ui/material_ui.dart';

/// All colors used in the app, in one place so the app can be restyled later.
/// Values come from design/screens/Design system.png.
///
/// Dart note: `static const` means the value belongs to the class itself
/// (like a static property on a JS class) and is fixed at compile time.
/// You use it as `AppColors.ink`, without creating an AppColors object.
class AppColors {
  // A private constructor (the leading underscore makes it private to this
  // file), so nobody can write `AppColors()` by accident.
  AppColors._();

  // ---------- Text and primary ----------

  /// Main text, primary (non-money) buttons, active states.
  static const Color ink = Color(0xFF18181B);

  /// Labels.
  static const Color text2 = Color(0xFF4A4A50);

  /// Captions, placeholders, inactive navigation items.
  static const Color muted = Color(0xFF66666C);

  /// Text and icons on ink backgrounds.
  static const Color onInk = Color(0xFFFFFFFF);

  // ---------- Accent (money actions only) ----------

  /// Amber. ONLY for money/commit actions (Charge, Confirm payment,
  /// New order) and count badges. Every other primary button is ink.
  static const Color accent = Color(0xFFF5B862);

  /// Selected / highlighted rows.
  static const Color accentSoft = Color(0xFFFDF0DC);

  /// Text on accentSoft, e.g. the "Refunded" chip. Not in the token list:
  /// picked from the Sales history screenshot so the text stays readable
  /// (amber itself is too light on its soft background).
  static const Color accentInk = Color(0xFF8A5300);

  // ---------- Surfaces ----------

  /// App background.
  static const Color background = Color(0xFFF4F4F2);

  /// Cards, dialogs, navigation rail.
  static const Color surface = Color(0xFFFFFFFF);

  /// Side panels (cart, payment summary).
  static const Color panel = Color(0xFFFAFAF9);

  /// Menu tiles, keypad keys, search field, segmented control track.
  static const Color tile = Color(0xFFF5F5F3);

  // ---------- Borders ----------

  /// Dividers and card outlines.
  static const Color border = Color(0xFFE6E6E3);

  /// Inputs and outlined buttons.
  static const Color borderStrong = Color(0xFFD4D4D0);

  // ---------- Status ----------

  /// Paid, change due.
  static const Color success = Color(0xFF1F7A4D);
  static const Color successSoft = Color(0xFFE6F4EC);

  /// Void, delete, "Short by".
  static const Color danger = Color(0xFFB42318);
  static const Color dangerSoft = Color(0xFFFDECEA);

  /// GCash.
  static const Color info = Color(0xFF1D4FB0);
  static const Color infoSoft = Color(0xFFE8EFFC);

  // ---------- Overlays ----------

  /// Dark layer behind dialogs (ink at 80%, as in Payment.png).
  static const Color scrim = Color(0xCC18181B);

  // ---------- Receipt preview ----------

  /// The 58mm "paper" strip and its print.
  static const Color receiptPaper = surface;
  static const Color receiptInk = ink;

  // ===================================================================
  // LEGACY names, kept only so the screens built before phase 5 still
  // compile while they are restyled one by one (steps 3–5). They point to
  // the new colors. Don't use them in new code; they will be deleted once
  // the order, payment and order-complete screens are rebuilt.
  // ===================================================================
  static const Color primary = ink;
  static const Color onPrimary = onInk;
  static const Color charge = accent;
  static const Color onCharge = ink;
  static const Color textPrimary = ink;
  static const Color textSecondary = text2;
  static const Color badge = accent;
  static const Color onBadge = ink;
  static const Color keypadKey = tile;
  static const Color keypadActionKey = tile;
}

/// How see-through disabled controls are (0 = invisible, 1 = solid).
class AppOpacity {
  AppOpacity._();

  static const double disabled = 0.4;
}
