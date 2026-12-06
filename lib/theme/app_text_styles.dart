import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';

/// Text styles: the type scale from Design system.png, all in Inter.
///
/// Inter is bundled in assets/fonts/ (see pubspec.yaml), so it works
/// offline. Money amounts should use tabular figures (every digit the same
/// width, so columns of prices line up and totals don't "jiggle" as they
/// change). Add `.tabular` to any style for that:
///
/// ```dart
/// Text(formatPeso(total), style: AppTextStyles.display.tabular)
/// ```
class AppTextStyles {
  AppTextStyles._();

  static const String fontFamily = 'Inter';

  // ---------- Type scale (size / weight) ----------

  /// 40/700. Big amounts: Total due, Change due.
  static const TextStyle display = TextStyle(
    fontFamily: fontFamily,
    fontSize: 40,
    fontWeight: FontWeight.w700,
    height: 1.15,
    color: AppColors.ink,
  );

  /// 22/700. Screen titles: "Menu", "Payment".
  static const TextStyle title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    height: 1.25,
    color: AppColors.ink,
  );

  /// 18/700. Section headings: "Order #0024", Total.
  static const TextStyle heading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1.3,
    color: AppColors.ink,
  );

  /// 16/600. Item names, buttons, tabs.
  static const TextStyle item = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: AppColors.ink,
  );

  /// 14/500. Body text, line items.
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.4,
    color: AppColors.ink,
  );

  /// 13/600. Field labels, chips, badges.
  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: AppColors.text2,
  );

  /// 12/500. Captions: "Regular · Large", "₱180.00 each".
  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.35,
    color: AppColors.muted,
  );

  // ---------- Component styles (built from the scale) ----------

  /// What the cashier types into text fields: item size, body weight.
  static final TextStyle input = item.copyWith(fontWeight: FontWeight.w500);

  /// Navigation rail labels ("Order", "History"): caption size, semibold.
  static final TextStyle navLabel = caption.copyWith(
    fontWeight: FontWeight.w600,
  );

  /// Number keypad digits. Larger than the scale so keys read at arm's
  /// length; matched to the keypad in Payment.png.
  static const TextStyle keypadKey = TextStyle(
    fontFamily: fontFamily,
    fontSize: 24,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// The receipt preview. It must be a monospace font (every character the
  /// same width), or the right-aligned amounts won't line up, just like on
  /// the thermal printer. 'monospace' is Android's built-in monospace font;
  /// the fallbacks cover Windows/macOS (tests) and the future web version.
  static const TextStyle receipt = TextStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: ['Roboto Mono', 'Consolas', 'Courier New', 'Courier'],
    fontSize: 13,
    height: 1.4,
    color: AppColors.receiptInk,
  );

  // ===================================================================
  // LEGACY styles, used by screens built before phase 5. They are deleted
  // once steps 3–5 rebuild those screens. Don't use them in new code.
  // ===================================================================
  static const TextStyle categoryTab = item;
  static const TextStyle tileName = item;
  static const TextStyle tilePrice = heading;
  static const TextStyle panelTitle = title;
  static const TextStyle cartItemName = item;
  static const TextStyle cartItemDetail = caption;
  static const TextStyle quantity = heading;
  static const TextStyle subtotal = body;
  static const TextStyle total = title;
  static const TextStyle chargeButton = heading;
  static const TextStyle dialogTitle = title;
  static const TextStyle sectionLabel = label;
  static const TextStyle amountLine = item;
  static const TextStyle totalDueLabel = heading;
  static const TextStyle totalDue = display;
  static const TextStyle cashInput = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );
  static const TextStyle cashPlaceholder = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.borderStrong,
  );
  static const TextStyle changeAmount = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.success,
  );
  static const TextStyle shortAmount = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.danger,
  );
  static const TextStyle button = item;
  static const TextStyle hint = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.danger,
  );
  static const TextStyle keypadDigit = keypadKey;
  static const TextStyle keypadAction = item;
  static const TextStyle completeTitle = title;
  static const TextStyle completeChange = TextStyle(
    fontFamily: fontFamily,
    fontSize: 56,
    fontWeight: FontWeight.w700,
    color: AppColors.success,
  );
  static const TextStyle completeDetail = body;
}

/// Adds `.tabular` to every TextStyle: the same style with tabular figures.
///
/// Dart note: an `extension` adds new members to an existing class without
/// changing or subclassing it (a bit like adding a method to a JS
/// prototype, but safe and only visible where this file is imported).
/// `get` defines a getter, so you write `.tabular` without parentheses.
extension TabularFigures on TextStyle {
  TextStyle get tabular =>
      copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
