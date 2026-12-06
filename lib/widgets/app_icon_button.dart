import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';

/// The look of an [AppIconButton].
enum AppIconButtonVariant {
  /// Ink square with a white icon (the "+" on menu tiles).
  normal,

  /// White with a grey outline (cart −, +, edit, clear order).
  outlined,

  /// Soft red with a red icon (remove from cart).
  danger,
}

/// A 44×44 square button with just an icon.
///
/// [semanticLabel] is required: it's what screen readers say ("Add
/// Americano", "Remove"), and what tests can find with `find.bySemanticsLabel`.
/// Pass `onPressed: null` to disable it.
class AppIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final AppIconButtonVariant variant;

  const AppIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.variant = AppIconButtonVariant.normal,
  });

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null;

    final (
      Color background,
      Color foreground,
      Color? border,
    ) = switch (variant) {
      AppIconButtonVariant.normal => (AppColors.ink, AppColors.onInk, null),
      AppIconButtonVariant.outlined => (
        AppColors.surface,
        AppColors.ink,
        AppColors.borderStrong,
      ),
      AppIconButtonVariant.danger => (
        AppColors.dangerSoft,
        AppColors.danger,
        null,
      ),
    };
    // Dart note: `(a, b, c)` above is a "record", a small fixed group of
    // values (like returning `[a, b, c]` from a JS function and
    // destructuring it, but each position keeps its own type).

    return Semantics(
      // container: its own node for screen readers (and tests), even inside
      // something tappable like a menu tile.
      container: true,
      button: true,
      enabled: isEnabled,
      label: semanticLabel,
      // Hide the icon from screen readers; the label above describes it.
      excludeSemantics: true,
      child: Opacity(
        opacity: isEnabled ? 1 : AppOpacity.disabled,
        child: SizedBox.square(
          dimension: AppSizes.iconButton,
          child: Material(
            color: background,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.input,
              side: border == null
                  ? BorderSide.none
                  : BorderSide(color: border, width: AppSizes.borderWidth),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: Icon(icon, size: AppSizes.icon, color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}
