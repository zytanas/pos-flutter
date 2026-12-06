import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/cart_item.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/section_card.dart';

/// One item in the cart, as a bordered white card:
///
/// ```
///   Spanish Latte                         ₱390.00
///   Large · Oat milk +₱35 · Extra shot +₱40
///   ₱195.00 each     [✎]  [−]  2  [+]  [🗑]
/// ```
///
/// The options line (size and add-ons) is left out for a one-size item
/// without add-ons, and so is the pencil's action: there's nothing to edit.
class CartItemCard extends StatelessWidget {
  final CartItem cartItem;

  /// Opens the size/add-on picker for this line. Null disables the pencil.
  final VoidCallback? onEdit;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onRemove;

  const CartItemCard({
    super.key,
    required this.cartItem,
    required this.onEdit,
    required this.onIncrease,
    required this.onDecrease,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final item = cartItem.menuItem;

    return SectionCard(
      padding: const EdgeInsets.all(AppSpacing.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(item.name, style: AppTextStyles.item)),
              const SizedBox(width: AppSpacing.s8),
              Text(
                formatPeso(cartItem.lineTotal),
                style: AppTextStyles.item.tabular,
              ),
            ],
          ),
          // Size and add-ons get the card's full width (under the name), so
          // several add-ons read as one line instead of being squeezed next
          // to the buttons.
          if (cartItem.optionsSummary.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              cartItem.optionsSummary,
              style: AppTextStyles.caption.copyWith(color: AppColors.text2),
            ),
          ],
          const SizedBox(height: AppSpacing.s8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${formatPeso(cartItem.unitPrice)} each',
                  style: AppTextStyles.caption.tabular,
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              AppIconButton(
                icon: Icons.edit_outlined,
                semanticLabel: 'Edit ${item.name}',
                variant: AppIconButtonVariant.outlined,
                onPressed: onEdit,
              ),
              const SizedBox(width: AppSpacing.s8),
              AppIconButton(
                icon: Icons.remove,
                semanticLabel: 'Decrease ${item.name}',
                variant: AppIconButtonVariant.outlined,
                onPressed: onDecrease,
              ),
              SizedBox(
                width: AppSizes.cartQuantityWidth,
                child: Text(
                  '${cartItem.quantity}',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.heading.tabular,
                ),
              ),
              AppIconButton(
                icon: Icons.add,
                semanticLabel: 'Increase ${item.name}',
                variant: AppIconButtonVariant.outlined,
                onPressed: onIncrease,
              ),
              const SizedBox(width: AppSpacing.s8),
              AppIconButton(
                icon: Icons.delete_outline,
                semanticLabel: 'Remove ${item.name}',
                variant: AppIconButtonVariant.danger,
                onPressed: onRemove,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shown in place of the cart items while the cart is empty.
class EmptyCartMessage extends StatelessWidget {
  const EmptyCartMessage({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.shopping_bag_outlined,
            size: AppSizes.iconXLarge,
            color: AppColors.muted,
          ),
          const SizedBox(height: AppSpacing.s12),
          Text(
            'No items yet.\nTap a menu item to add it.',
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
