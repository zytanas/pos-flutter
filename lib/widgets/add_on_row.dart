import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/widgets/manage_row_card.dart';

/// One add-on in Menu management's add-on list:
///
/// ```
///  ⠿  Oat milk                                         +₱35.00
///     Offered on 8 items
/// ```
///
/// Like MenuItemRow: drag by the ⠿ handle, tap to open the Edit add-on
/// panel.
class AddOnRow extends StatelessWidget {
  final AddOn addOn;

  /// How many menu items offer this add-on.
  final int itemCount;

  /// The drag handle, already wired up by the list.
  final Widget dragHandle;

  final VoidCallback onTap;
  final bool isSelected;

  const AddOnRow({
    super.key,
    required this.addOn,
    required this.itemCount,
    required this.dragHandle,
    required this.onTap,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    return ManageRowCard(
      onTap: onTap,
      isSelected: isSelected,
      child: Row(
        children: [
          dragHandle,
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(addOn.name, style: AppTextStyles.item),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  offeredOnText(itemCount),
                  style: AppTextStyles.body.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s16),
          Text(
            addOn.price == 0 ? 'Free' : '+${formatPeso(addOn.price)}',
            style: AppTextStyles.item.tabular,
          ),
          const SizedBox(width: AppSpacing.s16),
        ],
      ),
    );
  }
}

/// "Offered on 3 items", "Offered on 1 item", or "Not offered on any item
/// yet". Shared with the Edit add-on panel.
String offeredOnText(int itemCount) => switch (itemCount) {
  0 => 'Not offered on any item yet',
  1 => 'Offered on 1 item',
  _ => 'Offered on $itemCount items',
};
