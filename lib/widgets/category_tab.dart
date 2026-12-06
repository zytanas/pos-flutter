import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/count_badge.dart';

/// One pill tab in the category row: "Coffee  6".
///
/// Active: ink background, white label, amber count badge.
/// Inactive: no background, grey label, grey count badge.
class CategoryTab extends StatelessWidget {
  final String label;

  /// How many items are in this category.
  final int count;

  final bool isActive;
  final VoidCallback onTap;

  const CategoryTab({
    super.key,
    required this.label,
    required this.count,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isActive,
      child: Material(
        color: isActive ? AppColors.ink : Colors.transparent,
        borderRadius: AppRadius.button,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: AppSizes.buttonSmall,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppTextStyles.item.copyWith(
                    color: isActive ? AppColors.onInk : AppColors.text2,
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                CountBadge(count: count, highlighted: isActive),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
