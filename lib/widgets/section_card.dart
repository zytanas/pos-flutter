import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';

/// White card with a thin border and rounded corners. Used for the cart
/// items, the totals summary, the discount card and the change-due card.
class SectionCard extends StatelessWidget {
  final Widget child;

  /// Space inside the card. Defaults to 16 on all sides.
  final EdgeInsetsGeometry padding;

  /// Background. Defaults to white; use AppColors.accentSoft to highlight.
  final Color color;

  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.s16),
    this.color = AppColors.surface,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadius.card,
        border: Border.all(
          color: AppColors.border,
          width: AppSizes.borderWidth,
        ),
      ),
      child: child,
    );
  }
}
