import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// Amber "×2" badge: how many of a menu item are already in the cart.
class QtyBadge extends StatelessWidget {
  final int quantity;

  const QtyBadge({super.key, required this.quantity});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s8,
        vertical: AppSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: AppRadius.pill,
      ),
      child: Text(
        '×$quantity',
        style: AppTextStyles.label.tabular.copyWith(color: AppColors.ink),
      ),
    );
  }
}

/// Small number badge next to a label, e.g. the "6" in the "Coffee" tab.
/// Amber when [highlighted] (on an active tab), grey otherwise.
class CountBadge extends StatelessWidget {
  final int count;
  final bool highlighted;

  const CountBadge({super.key, required this.count, this.highlighted = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: AppSpacing.s24),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s8,
        vertical: AppSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.accent : AppColors.border,
        borderRadius: AppRadius.chip,
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: AppTextStyles.label.tabular.copyWith(
          color: highlighted ? AppColors.ink : AppColors.text2,
        ),
      ),
    );
  }
}
