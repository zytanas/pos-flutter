import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/count_badge.dart';
import 'package:pos_flutter/widgets/status_chip.dart';

/// A text-only tile in the menu grid:
///
/// ```
///   Spanish Latte     [×2]
///   Regular · Large
///
///   ₱160.00            [+]
/// ```
///
/// Tapping anywhere on the tile (or the + button) adds it to the cart (the
/// order screen opens the size/add-on picker first if the item has
/// options). The amber ×N badge shows how many are already in the cart.
///
/// A sold-out item shows a red "Sold out" chip instead of +, and can't be
/// tapped.
class MenuTile extends StatelessWidget {
  final MenuItem item;

  /// Shown under the name when the item has only one size ("Pastries").
  final String categoryName;

  /// How many of this item are in the cart (0 = not in cart).
  final int quantityInCart;

  /// Dart note: `VoidCallback` is a function that takes nothing and returns
  /// nothing, like `() => void` in TypeScript.
  final VoidCallback onTap;

  const MenuTile({
    super.key,
    required this.item,
    required this.categoryName,
    required this.onTap,
    this.quantityInCart = 0,
  });

  @override
  Widget build(BuildContext context) {
    final soldOut = !item.isAvailable;
    // Sold-out tiles are white with an outline and muted text, so they
    // read as "not available" next to the grey tiles (Order screen.png).
    final textColor = soldOut ? AppColors.muted : AppColors.ink;

    // Material + InkWell gives the "ripple" feedback when tapped.
    return Material(
      color: soldOut ? AppColors.surface : AppColors.tile,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.tile,
        side: soldOut
            ? const BorderSide(
                color: AppColors.border,
                width: AppSizes.borderWidth,
              )
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // null: a sold-out tile can't be tapped (and shows no ripple).
        onTap: soldOut ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      style: AppTextStyles.item.copyWith(color: textColor),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Dart note: `if` inside a list adds the item only when
                  // the condition is true, like `v-if` on a child element.
                  if (quantityInCart > 0) ...[
                    const SizedBox(width: AppSpacing.s8),
                    QtyBadge(quantity: quantityInCart),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.s4),
              // Sizes ("Regular · Large"), or the category for one-size
              // items like pastries.
              Text(
                item.sizeSummary ?? categoryName,
                style: AppTextStyles.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              // Spacer pushes the price row to the bottom of the tile.
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    // The price never wraps: if the chip next to it leaves
                    // too little room, it shrinks a little instead.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        // The first (default) size's price.
                        formatPeso(item.defaultSize.price),
                        style: AppTextStyles.heading.tabular.copyWith(
                          color: textColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  if (soldOut)
                    const StatusChip(type: StatusChipType.soldOut)
                  else
                    AppIconButton(
                      icon: Icons.add,
                      semanticLabel: 'Add ${item.name}',
                      onPressed: onTap,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
