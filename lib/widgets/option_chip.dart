import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// A pill the cashier taps to pick or unpick an option, e.g. a size
/// ("Large ₱160") or an add-on ("Oat milk +₱35"):
///
/// ```
///   ( ✓ Oat milk +₱35 )   selected: ink with white text and a check
///   ( Vanilla syrup +₱25 ) not selected: white with a grey outline
/// ```
///
/// Matches the add-on chips in Menu management.png. It only shows the
/// state it's given; the parent decides what a tap does (one choice for
/// sizes, several for add-ons).
class OptionChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const OptionChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = isSelected ? AppColors.onInk : AppColors.ink;

    return Semantics(
      container: true,
      button: true,
      // Screen readers (and tests) hear "selected" for the chosen ones.
      selected: isSelected,
      child: Material(
        color: isSelected ? AppColors.ink : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.pill,
          side: BorderSide(
            color: isSelected ? AppColors.ink : AppColors.borderStrong,
            width: AppSizes.borderWidth,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSizes.buttonSmall),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isSelected) ...[
                    Icon(Icons.check, size: AppSizes.icon, color: foreground),
                    const SizedBox(width: AppSpacing.s4),
                  ],
                  Text(
                    label,
                    style: AppTextStyles.item.tabular.copyWith(
                      color: foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
