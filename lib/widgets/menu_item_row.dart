import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_switch.dart';

/// One item in Menu management's list (Menu management.png):
///
/// ```
///  ⠿  Americano                              Available  [●  ]
///     Regular ₱120.00 · Large ₱140.00
/// ```
///
/// The ⠿ handle is for dragging the row to a new place; the parent wraps
/// it in a drag listener and passes it in as [dragHandle]. The switch marks
/// the item available or sold out.
class MenuItemRow extends StatelessWidget {
  final MenuItem item;

  /// The drag handle, already wired up by the list.
  final Widget dragHandle;

  /// Called with the new value when the switch is flipped. Null disables
  /// the switch (e.g. while the change is being saved).
  final ValueChanged<bool>? onAvailableChanged;

  const MenuItemRow({
    super.key,
    required this.item,
    required this.dragHandle,
    required this.onAvailableChanged,
  });

  @override
  Widget build(BuildContext context) {
    final available = item.isAvailable;

    return Container(
      constraints: const BoxConstraints(
        minHeight: AppSizes.manageItemRowHeight,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s8,
        vertical: AppSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.card,
        border: Border.all(
          color: AppColors.border,
          width: AppSizes.borderWidth,
        ),
      ),
      child: Row(
        children: [
          dragHandle,
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: AppTextStyles.item),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  item.priceSummary,
                  style: AppTextStyles.body.tabular.copyWith(
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s16),
          Text(
            available ? 'Available' : 'Sold out',
            style: AppTextStyles.item.copyWith(
              color: available ? AppColors.success : AppColors.danger,
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          AppSwitch(
            value: available,
            // Green when on, as in the design: "Available" is good news.
            activeColor: AppColors.success,
            onChanged: onAvailableChanged,
            semanticLabel: '${item.name} available',
          ),
          const SizedBox(width: AppSpacing.s8),
        ],
      ),
    );
  }
}
