import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/cart_item.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/utils/date_time_format.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/cart_item_card.dart';
import 'package:pos_flutter/widgets/section_card.dart';

/// The cart on the right of the order screen (Order screen.png):
///
/// - header: "New order", start time, Dine in selector, clear button
/// - the cart items as cards
/// - summary card (subtotal, discount, total)
/// - "Add Senior / PWD discount" row
/// - Hold and the amber "Charge ₱___" button
///
/// It only *displays* the cart. Every change goes back to the order screen
/// through the callbacks, because the order screen owns the cart data.
class CartPanel extends StatelessWidget {
  final List<CartItem> cartItems;
  final int subtotal;
  final int total;

  /// When the first item was added; null while the cart is empty.
  final DateTime? orderStartedAt;

  final ValueChanged<CartItem> onIncrease;
  final ValueChanged<CartItem> onDecrease;
  final ValueChanged<CartItem> onRemove;

  /// The pencil on a line: change its size or add-ons.
  final ValueChanged<CartItem> onEdit;
  final VoidCallback onClear;
  final VoidCallback onCharge;

  /// Opens the payment dialog with the Senior/PWD discount switched on.
  final VoidCallback onChargeWithDiscount;

  const CartPanel({
    super.key,
    required this.cartItems,
    required this.subtotal,
    required this.total,
    required this.orderStartedAt,
    required this.onIncrease,
    required this.onDecrease,
    required this.onRemove,
    required this.onEdit,
    required this.onClear,
    required this.onCharge,
    required this.onChargeWithDiscount,
  });

  @override
  Widget build(BuildContext context) {
    final isEmpty = cartItems.isEmpty;

    return Container(
      width: AppSizes.cartPanelWidth,
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(
          left: BorderSide(
            color: AppColors.border,
            width: AppSizes.borderWidth,
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s24,
        AppSpacing.s16,
        AppSpacing.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(isEmpty),
          const SizedBox(height: AppSpacing.s16),
          Expanded(
            child: isEmpty ? const EmptyCartMessage() : _buildItemList(),
          ),
          const SizedBox(height: AppSpacing.s16),
          _buildSummary(),
          const SizedBox(height: AppSpacing.s12),
          _DiscountRow(onTap: isEmpty ? null : onChargeWithDiscount),
          const SizedBox(height: AppSpacing.s12),
          _buildActions(isEmpty),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isEmpty) {
    // The order number is given by the database when the sale is saved,
    // so it shows on the Order complete screen, not here.
    final startedAt = orderStartedAt;
    final subtitle = startedAt == null
        ? 'Today'
        : 'Today · ${formatTime(startedAt)}';

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('New order', style: AppTextStyles.title),
              Text(
                subtitle,
                style: AppTextStyles.body.copyWith(color: AppColors.muted),
              ),
            ],
          ),
        ),
        const _OrderTypeSelector(),
        const SizedBox(width: AppSpacing.s8),
        AppIconButton(
          icon: Icons.delete_outline,
          semanticLabel: 'Clear cart',
          variant: AppIconButtonVariant.outlined,
          // Passing `null` as onPressed disables a button.
          onPressed: isEmpty ? null : onClear,
        ),
      ],
    );
  }

  Widget _buildItemList() {
    return ListView.separated(
      itemCount: cartItems.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppSpacing.s12),
      itemBuilder: (context, index) {
        final cartItem = cartItems[index];
        return CartItemCard(
          // A key helps Flutter keep each card matched to the right item
          // when cards are added or removed (like `:key` in a Vue v-for).
          // ObjectKey uses the cart line itself, because one item can have
          // several lines (one per size).
          key: ObjectKey(cartItem),
          cartItem: cartItem,
          onIncrease: () => onIncrease(cartItem),
          onDecrease: () => onDecrease(cartItem),
          onRemove: () => onRemove(cartItem),
          // Only items with sizes or add-ons have something to edit.
          onEdit: cartItem.menuItem.hasOptions ? () => onEdit(cartItem) : null,
        );
      },
    );
  }

  Widget _buildSummary() {
    // The discount is chosen in the payment dialog, so the cart never has
    // one yet; the row is there so the summary matches the dialog.
    const discount = 0;
    final mutedBody = AppTextStyles.body.copyWith(color: AppColors.text2);

    return SectionCard(
      child: Column(
        children: [
          _summaryLine('Subtotal', formatPeso(subtotal), mutedBody),
          const SizedBox(height: AppSpacing.s8),
          _summaryLine('Discount', formatPeso(discount), mutedBody),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.s12),
            child: Divider(),
          ),
          Row(
            children: [
              const Expanded(
                child: Text('Total', style: AppTextStyles.heading),
              ),
              Text(formatPeso(total), style: AppTextStyles.totalAmount),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryLine(String label, String amount, TextStyle style) {
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        Text(amount, style: style.tabular),
      ],
    );
  }

  Widget _buildActions(bool isEmpty) {
    return Row(
      children: [
        // Flutter note: `flex` works like CSS `flex-grow`: Hold gets 1
        // share of the width, Charge gets 2.
        const Expanded(
          child: AppButton(
            label: 'Hold',
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.large,
            onPressed: null, // phase 12: hold/park orders
          ),
        ),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          flex: 2,
          child: AppButton(
            label: 'Charge ${formatPeso(total)}',
            variant: AppButtonVariant.charge,
            size: AppButtonSize.large,
            onPressed: isEmpty ? null : onCharge,
          ),
        ),
      ],
    );
  }
}

/// "Dine in ⌄" selector. Visual only for now: Dine-in/Takeout comes in
/// phase 12 (order extras).
class _OrderTypeSelector extends StatelessWidget {
  const _OrderTypeSelector();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Order type: Dine in',
      excludeSemantics: true,
      child: Container(
        height: AppSizes.buttonSmall,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.input,
          border: Border.all(
            color: AppColors.borderStrong,
            width: AppSizes.borderWidth,
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Dine in', style: AppTextStyles.item),
            SizedBox(width: AppSpacing.s4),
            Icon(Icons.expand_more, size: AppSizes.icon, color: AppColors.ink),
          ],
        ),
      ),
    );
  }
}

/// The "🏷 Add Senior / PWD discount  ›" row under the summary.
class _DiscountRow extends StatelessWidget {
  /// Null disables the row (empty cart).
  final VoidCallback? onTap;

  const _DiscountRow({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isEnabled = onTap != null;

    return Semantics(
      button: true,
      enabled: isEnabled,
      child: Opacity(
        opacity: isEnabled ? 1 : AppOpacity.disabled,
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.card,
            side: const BorderSide(
              color: AppColors.border,
              width: AppSizes.borderWidth,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: AppSizes.button,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
              child: const Row(
                children: [
                  Icon(
                    Icons.sell_outlined,
                    size: AppSizes.icon,
                    color: AppColors.ink,
                  ),
                  SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Text(
                      'Add Senior / PWD discount',
                      style: AppTextStyles.item,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: AppSizes.icon,
                    color: AppColors.ink,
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
