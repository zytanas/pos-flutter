import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/cart_item.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';

/// One line in the cart:
///
///   Café Latte                       ₱280.00
///   ₱140.00 each        [🗑]  [−]  2  [+]
class CartItemRow extends StatelessWidget {
  final CartItem cartItem;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onRemove;

  const CartItemRow({
    super.key,
    required this.cartItem,
    required this.onIncrease,
    required this.onDecrease,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final item = cartItem.menuItem;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(item.name, style: AppTextStyles.cartItemName),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                formatPeso(cartItem.lineTotal),
                style: AppTextStyles.cartItemName,
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${formatPeso(item.price)} each',
                  style: AppTextStyles.cartItemDetail,
                ),
              ),
              IconButton(
                onPressed: onRemove,
                tooltip: 'Remove ${item.name}',
                icon: const Icon(Icons.delete_outline),
                color: AppColors.danger,
                style: _squareButtonStyle,
              ),
              const SizedBox(width: AppSpacing.sm),
              IconButton.outlined(
                onPressed: onDecrease,
                tooltip: 'Decrease quantity',
                icon: const Icon(Icons.remove),
                style: _squareButtonStyle,
              ),
              SizedBox(
                width: 48,
                child: Text(
                  '${cartItem.quantity}',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.quantity,
                ),
              ),
              IconButton.outlined(
                onPressed: onIncrease,
                tooltip: 'Increase quantity',
                icon: const Icon(Icons.add),
                style: _squareButtonStyle,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Every icon button in the row is at least 56×56 (the min tap target).
final ButtonStyle _squareButtonStyle = IconButton.styleFrom(
  minimumSize: const Size(AppSpacing.minTapTarget, AppSpacing.minTapTarget),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppSpacing.radius),
  ),
);
