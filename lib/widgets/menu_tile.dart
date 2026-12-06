import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';

/// A tappable tile in the menu grid showing the item's name and price.
/// When the item is already in the cart, a small badge shows how many.
class MenuTile extends StatelessWidget {
  final MenuItem item;

  /// How many of this item are in the cart (0 = not in cart).
  final int quantityInCart;

  /// Dart note: `VoidCallback` is a function that takes nothing and returns
  /// nothing, like `() => void` in TypeScript.
  final VoidCallback onTap;

  const MenuTile({
    super.key,
    required this.item,
    required this.onTap,
    this.quantityInCart = 0,
  });

  @override
  Widget build(BuildContext context) {
    // Material + InkWell gives the "ripple" feedback when tapped.
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Expanded takes up the free space, pushing the price to
                  // the bottom (like `flex: 1` in CSS).
                  Expanded(
                    child: Text(
                      item.name,
                      style: AppTextStyles.tileName,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(formatPeso(item.price), style: AppTextStyles.tilePrice),
                ],
              ),
            ),
            // Dart note: `if` inside a list adds the item only when the
            // condition is true, like `v-if` on a child element.
            if (quantityInCart > 0)
              Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.sm,
                child: _QuantityBadge(quantity: quantityInCart),
              ),
          ],
        ),
      ),
    );
  }
}

/// The small orange "×2" bubble. The leading underscore makes this class
/// private to this file, since nothing else needs it.
class _QuantityBadge extends StatelessWidget {
  final int quantity;

  const _QuantityBadge({required this.quantity});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.badge,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
      ),
      child: Text(
        '×$quantity',
        style: const TextStyle(
          color: AppColors.onBadge,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    );
  }
}
