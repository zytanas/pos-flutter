import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// The look of an [AppButton].
///
/// Rule from the design system: amber ([charge]) is ONLY for money/commit
/// actions (Charge, Confirm payment, New order). Every other main button is
/// [primary] (ink).
enum AppButtonVariant {
  /// Amber with ink text. Money actions only.
  charge,

  /// Ink with white text. The default for main actions ("Save changes").
  primary,

  /// White with a grey outline ("Hold", "Cancel", quick bill buttons).
  secondary,

  /// Soft red with red text ("Void").
  danger,

  /// White with a red outline and red text ("Refund"): a money-returning
  /// action, shown next to [danger] without looking the same.
  dangerOutline,
}

/// How tall an [AppButton] is.
enum AppButtonSize {
  /// 44px: quick bill buttons and other compact buttons.
  small,

  /// 52px: regular main actions (Cancel, Hold, Print receipt).
  regular,

  /// 56px: the biggest money actions (Charge, Confirm payment, New order).
  large,
}

/// The app's standard button. Build every button from this instead of
/// styling Material buttons by hand, so restyling happens in one place.
///
/// ```dart
/// AppButton(
///   label: 'Charge ₱625.00',
///   variant: AppButtonVariant.charge,
///   size: AppButtonSize.large,
///   onPressed: _charge,
/// )
/// ```
///
/// Pass `onPressed: null` to disable it (it fades out and ignores taps).
/// The button is as wide as its label; put it in `Expanded` or a
/// `SizedBox(width: ...)` to make it wider.
class AppButton extends StatelessWidget {
  final String label;

  /// Dart note: the `?` in `VoidCallback?` means the value may be null,
  /// like an optional prop in Vue. Here, null means "disabled".
  final VoidCallback? onPressed;

  final AppButtonVariant variant;
  final AppButtonSize size;

  /// Optional icon before the label (e.g. a printer for "Print receipt").
  final IconData? icon;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.regular,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _colorsFor(variant);
    final isEnabled = onPressed != null;

    final height = switch (size) {
      AppButtonSize.small => AppSizes.buttonSmall,
      AppButtonSize.regular => AppSizes.button,
      AppButtonSize.large => AppSizes.buttonLarge,
    };
    final textStyle =
        (size == AppButtonSize.small
                ? AppTextStyles.item
                : AppTextStyles.heading)
            .tabular
            .copyWith(color: colors.foreground);
    final horizontalPadding = size == AppButtonSize.small
        ? AppSpacing.s16
        : AppSpacing.s24;

    final shape = RoundedRectangleBorder(
      borderRadius: AppRadius.button,
      side: colors.border == null
          ? BorderSide.none
          : BorderSide(color: colors.border!, width: AppSizes.borderWidth),
    );

    // Flutter note: Material + InkWell is the basic recipe for a custom
    // button: Material paints the background and shape, InkWell detects the
    // tap and shows the ripple. `clipBehavior` keeps the ripple inside the
    // rounded corners.
    return Semantics(
      // container: its own node for screen readers (and tests), even inside
      // something tappable like a menu tile.
      container: true,
      button: true,
      enabled: isEnabled,
      child: Opacity(
        opacity: isEnabled ? 1 : AppOpacity.disabled,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height, minWidth: height),
          child: Material(
            color: colors.background,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: AppSizes.icon, color: colors.foreground),
                      const SizedBox(width: AppSpacing.s8),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        style: textStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static _ButtonColors _colorsFor(AppButtonVariant variant) {
    // Dart note: `switch` can be an expression that returns a value, and
    // Dart checks that every enum value is handled.
    return switch (variant) {
      AppButtonVariant.charge => const _ButtonColors(
        background: AppColors.accent,
        foreground: AppColors.ink,
      ),
      AppButtonVariant.primary => const _ButtonColors(
        background: AppColors.ink,
        foreground: AppColors.onInk,
      ),
      AppButtonVariant.secondary => const _ButtonColors(
        background: AppColors.surface,
        foreground: AppColors.ink,
        border: AppColors.borderStrong,
      ),
      AppButtonVariant.danger => const _ButtonColors(
        background: AppColors.dangerSoft,
        foreground: AppColors.danger,
      ),
      AppButtonVariant.dangerOutline => const _ButtonColors(
        background: AppColors.surface,
        foreground: AppColors.danger,
        border: AppColors.danger,
      ),
    };
  }
}

/// Background, text and (optional) border color of one button variant.
class _ButtonColors {
  final Color background;
  final Color foreground;
  final Color? border;

  const _ButtonColors({
    required this.background,
    required this.foreground,
    this.border,
  });
}
