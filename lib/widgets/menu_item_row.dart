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
/// the item available or sold out. Tapping anywhere else opens the item in
/// the Edit item panel; the open one is highlighted in amber.
class MenuItemRow extends StatelessWidget {
  final MenuItem item;

  /// The drag handle, already wired up by the list.
  final Widget dragHandle;

  /// Called with the new value when the switch is flipped. Null disables
  /// the switch (e.g. while the change is being saved).
  final ValueChanged<bool>? onAvailableChanged;

  /// Opens the item for editing.
  final VoidCallback onTap;

  /// True while this item is open in the Edit item panel.
  final bool isSelected;

  const MenuItemRow({
    super.key,
    required this.item,
    required this.dragHandle,
    required this.onAvailableChanged,
    required this.onTap,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final available = item.isAvailable;

    // Flutter note: Material paints the card (color, rounded border) and
    // InkWell makes it tappable with a ripple. The handle and the switch
    // inside still get their own taps and drags first.
    return Semantics(
      selected: isSelected,
      child: Material(
        color: isSelected ? AppColors.accentSoft : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.card,
          side: BorderSide(
            color: isSelected ? AppColors.accent : AppColors.border,
            width: AppSizes.borderWidth,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppSizes.manageItemRowHeight,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s8,
              vertical: AppSpacing.s12,
            ),
            child: _buildContent(available),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(bool available) {
    return Row(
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
    );
  }
}
