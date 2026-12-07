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

  /// The amounts in the payment dialog's "Cash received" and "Change"
  /// boxes. Matched to Payment.png; color is set where it's used.
  static const TextStyle cashAmount = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 1.15,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// The cart's Total amount: between title and display, matched to
  /// Order screen.png so it's the strongest number in the cart.
  static const TextStyle totalAmount = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.2,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Table cells (Sales history): item size at body weight, so rows read
  /// at arm's length. The order number uses [item] (semibold) instead.
  static final TextStyle tableCell = item.copyWith(fontWeight: FontWeight.w500);

  /// Table column headings ("Order", "Time"): label size, muted.
  static final TextStyle tableHeader = label.copyWith(color: AppColors.muted);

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

  /// "Order #24 complete". Bigger than [title]: it's the one message on
  /// the screen. Matched to "Order complete + receipt.png".
  static const TextStyle completeTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 1.2,
    color: AppColors.ink,
  );

  /// The line under it ("Paid with cash · 10:43 AM") and the small labels
  /// in the summary card ("Total paid"): item size, body weight, muted.
  static const TextStyle completeDetail = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 1.3,
    color: AppColors.muted,
  );

  /// The owner's recovery code ("7KQ4-M9TX-3WPA"): big, monospace and
  /// spaced out, so it's easy to copy by hand without mixing up letters.
  static const TextStyle recoveryCode = TextStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: ['Roboto Mono', 'Consolas', 'Courier New', 'Courier'],
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: 2,
    color: AppColors.ink,
  );

  /// The change to hand back, the biggest number in the app so the cashier
  /// can read it from arm's length. Matched to the screenshot.
  static const TextStyle changeDue = TextStyle(
    fontFamily: fontFamily,
    fontSize: 64,
    fontWeight: FontWeight.w700,
    height: 1.1,
    color: AppColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );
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
