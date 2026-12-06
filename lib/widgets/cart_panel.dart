import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/cart_item.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/widgets/cart_item_row.dart';

/// The right-hand panel: header with "Clear", the list of cart items,
/// subtotal/total, and the big "Charge" button.
///
/// Like CategoryTabs, it only *displays* the cart. Every change goes back to
/// the order screen through the callbacks, which owns the cart data.
class CartPanel extends StatelessWidget {
  final List<CartItem> cartItems;
  final int subtotal;
  final int total;
  final ValueChanged<CartItem> onIncrease;
  final ValueChanged<CartItem> onDecrease;
  final ValueChanged<CartItem> onRemove;
  final VoidCallback onClear;

  /// `null` disables the Charge button (used while an order is saving, so
  /// a double tap can't save the same order twice).
  final VoidCallback? onCharge;

  const CartPanel({
    super.key,
    required this.cartItems,
    required this.subtotal,
    required this.total,
    required this.onIncrease,
    required this.onDecrease,
    required this.onRemove,
    required this.onClear,
    required this.onCharge,
  });

  @override
  Widget build(BuildContext context) {
    final isEmpty = cartItems.isEmpty;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(left: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        children: [
          _buildHeader(isEmpty),
          const Divider(height: 1),
          Expanded(child: isEmpty ? _buildEmptyMessage() : _buildItemList()),
          const Divider(height: 1),
          _buildTotals(isEmpty),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isEmpty) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text('Current Order', style: AppTextStyles.panelTitle),
          ),
          TextButton.icon(
            // Passing `null` as onPressed disables a button in Flutter.
            onPressed: isEmpty ? null : onClear,
            icon: const Icon(Icons.delete_sweep_outlined),
            label: const Text('Clear', style: TextStyle(fontSize: 18)),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyMessage() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.shopping_basket_outlined,
              size: 56,
              color: AppColors.textSecondary,
            ),
            SizedBox(height: AppSpacing.md),
            Text(
              'No items yet.\nTap a menu item to add it.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemList() {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      itemCount: cartItems.length,
      separatorBuilder: (context, index) =>
          const Divider(height: 1, indent: AppSpacing.md),
      itemBuilder: (context, index) {
        final cartItem = cartItems[index];
        return CartItemRow(
          // A key helps Flutter keep each row matched to the right item
          // when rows are added or removed (like `:key` in a Vue v-for).
          key: ValueKey(cartItem.menuItem.id),
          cartItem: cartItem,
          onIncrease: () => onIncrease(cartItem),
          onDecrease: () => onDecrease(cartItem),
          onRemove: () => onRemove(cartItem),
        );
      },
    );
  }

  Widget _buildTotals(bool isEmpty) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Subtotal', style: AppTextStyles.subtotal),
              Text(formatPeso(subtotal), style: AppTextStyles.subtotal),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total', style: AppTextStyles.total),
              Text(formatPeso(total), style: AppTextStyles.total),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: isEmpty ? null : onCharge,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.charge,
              foregroundColor: AppColors.onCharge,
              minimumSize: const Size.fromHeight(AppSpacing.chargeButtonHeight),
              textStyle: AppTextStyles.chargeButton,
            ),
            child: Text('Charge ${formatPeso(total)}'),
          ),
        ],
      ),
    );
  }
}
