import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';

/// Text styles. Sizes are large on purpose: cashiers read the screen at
/// arm's length.
class AppTextStyles {
  AppTextStyles._();

  static const TextStyle categoryTab = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle tileName = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.2,
  );

  static const TextStyle tilePrice = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
  );

  static const TextStyle panelTitle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static const TextStyle cartItemName = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static const TextStyle cartItemDetail = TextStyle(
    fontSize: 15,
    color: AppColors.textSecondary,
  );

  static const TextStyle quantity = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static const TextStyle body = TextStyle(
    fontSize: 16,
    color: AppColors.textSecondary,
  );

  static const TextStyle subtotal = TextStyle(
    fontSize: 18,
    color: AppColors.textSecondary,
  );

  static const TextStyle total = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
  );

  static const TextStyle chargeButton = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
  );

  // ---------- Payment dialog ----------

  static const TextStyle dialogTitle = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  /// Small headings inside the dialog ("Discount", "Payment method").
  static const TextStyle sectionLabel = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.textSecondary,
  );

  /// Subtotal and discount lines.
  static const TextStyle amountLine = TextStyle(
    fontSize: 22,
    color: AppColors.textPrimary,
  );

  static const TextStyle totalDueLabel = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static const TextStyle totalDue = TextStyle(
    fontSize: 44,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
  );

  /// What the cashier types in the dialog's text fields.
  static const TextStyle input = TextStyle(
    fontSize: 22,
    color: AppColors.textPrimary,
  );

  /// The big "cash received" field.
  static const TextStyle cashInput = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static const TextStyle changeAmount = TextStyle(
    fontSize: 40,
    fontWeight: FontWeight.w800,
    color: AppColors.success,
  );

  /// "Short by ₱45.00": same size as the change, in red.
  static const TextStyle shortAmount = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w800,
    color: AppColors.danger,
  );

  /// Dialog buttons (Cancel, Confirm, quick cash buttons, segments).
  static const TextStyle button = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
  );

  /// Why Confirm is disabled, shown next to it.
  static const TextStyle hint = TextStyle(
    fontSize: 16,
    color: AppColors.danger,
  );

  /// "₱0.00" in the cash display before anything is entered.
  static const TextStyle cashPlaceholder = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.border,
  );

  // ---------- Number keypad ----------

  static const TextStyle keypadDigit = TextStyle(
    fontSize: 30,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  /// The "Clear" key's label (smaller than the digits, since it's a word).
  static const TextStyle keypadAction = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  // ---------- Order complete screen ----------

  static const TextStyle completeTitle = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
  );

  static const TextStyle completeChange = TextStyle(
    fontSize: 56,
    fontWeight: FontWeight.w800,
    color: AppColors.success,
  );

  static const TextStyle completeDetail = TextStyle(
    fontSize: 22,
    color: AppColors.textSecondary,
  );

  // ---------- Receipt preview ----------

  /// The receipt text. It must be a monospace font (every character the same
  /// width), or the right-aligned amounts won't line up, just like on the
  /// thermal printer. 'monospace' is Android's built-in monospace font; the
  /// fallbacks cover Windows/macOS (tests) and the future web version.
  static const TextStyle receipt = TextStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: ['Roboto Mono', 'Consolas', 'Courier New', 'Courier'],
    fontSize: 16,
    height: 1.35,
    color: AppColors.receiptInk,
  );
}
