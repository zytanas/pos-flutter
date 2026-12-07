import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/checkout_math.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/utils/date_time_format.dart';
import 'package:pos_flutter/utils/order_number.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/section_card.dart';
import 'package:pos_flutter/widgets/status_chip.dart';

/// The right side of Sales history (Sales history.png): everything about
/// one order.
///
/// ```
/// Order #0024                      [Paid]
/// Date              Dec 6, 2026 · 10:43 AM
/// Cashier                              Ana
/// ┌──────────────────────────────────────┐
/// │ 2× Spanish Latte          ₱360.00     │
/// │    Large                              │
/// │ Subtotal                  ₱625.00     │
/// │ Senior discount (20%)    −₱125.00     │
/// │ Total                     ₱500.00     │
/// └──────────────────────────────────────┘
/// Payment                             Cash
/// Cash received                  ₱1,000.00
/// Change                           ₱500.00
/// Senior            Juan Dela Cruz · SC-123
///
/// [        View receipt        ]
/// [ Refund ]          [ Void order ]
/// ```
///
/// A voided or refunded order also shows who did it, when and why, and has
/// no Refund / Void buttons (it can only happen once).
class SaleDetailPanel extends StatelessWidget {
  /// The order to show, or null when no row has been tapped yet.
  final Sale? sale;

  /// True while the tapped order is loading.
  final bool isLoading;

  final VoidCallback? onViewReceipt;

  /// Null disables the button (e.g. while not wired up yet).
  final VoidCallback? onRefund;
  final VoidCallback? onVoid;

  const SaleDetailPanel({
    super.key,
    required this.sale,
    this.isLoading = false,
    this.onViewReceipt,
    this.onRefund,
    this.onVoid,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSizes.saleDetailPanelWidth,
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(
          left: BorderSide(
            color: AppColors.border,
            width: AppSizes.borderWidth,
          ),
        ),
      ),
      child: _buildContent(),
    );
  }

  Widget _buildContent() {
    final sale = this.sale;
    if (isLoading && sale == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (sale == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s32),
          child: Text(
            'Tap an order to see its details.',
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(color: AppColors.muted),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.s24),
            children: [
              _buildTitle(sale),
              const SizedBox(height: AppSpacing.s16),
              _infoRow(
                'Date',
                '${formatDate(sale.createdAt)} · ${formatTime(sale.createdAt)}',
              ),
              // Sales from before staff profiles (phase 9) have no cashier.
              _infoRow('Cashier', sale.cashierName ?? '—'),
              const SizedBox(height: AppSpacing.s16),
              _buildItemsCard(sale),
              const SizedBox(height: AppSpacing.s16),
              ..._buildPaymentRows(sale),
              // Dart note: `case final r?` checks for null and gives a
              // non-null `r` to use, all in one step.
              if (sale.reversal case final reversal?) ...[
                const SizedBox(height: AppSpacing.s16),
                _buildReversalCard(reversal, sale.payment?.method),
              ],
            ],
          ),
        ),
        _buildButtons(sale),
      ],
    );
  }

  Widget _buildTitle(Sale sale) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Order ${formatOrderNumber(sale.id!)}',
            style: AppTextStyles.title,
          ),
        ),
        StatusChip(type: StatusChipType.forSaleStatus(sale.status)),
      ],
    );
  }

  /// Muted label on the left, value on the right.
  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.body.copyWith(color: AppColors.muted),
          ),
          const SizedBox(width: AppSpacing.s16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTextStyles.body.tabular.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// One line with an amount on the right (items card).
  Widget _amountRow(
    String label,
    String amount, {
    TextStyle? style,
    TextStyle? amountStyle,
  }) {
    final labelStyle = style ?? AppTextStyles.body;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: labelStyle)),
        const SizedBox(width: AppSpacing.s8),
        Text(amount, style: (amountStyle ?? labelStyle).tabular),
      ],
    );
  }

  Widget _buildItemsCard(Sale sale) {
    final discount = sale.discount;
    final isVoided = sale.status == SaleStatus.voided;
    final totalStyle = AppTextStyles.heading.copyWith(
      // Struck through like in the table: a voided order never happened.
      decoration: isVoided ? TextDecoration.lineThrough : null,
      color: isVoided ? AppColors.muted : AppColors.ink,
    );

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in sale.items) ...[
            _amountRow(
              '${item.quantity}× ${item.name}',
              formatPeso(item.lineTotal),
            ),
            if (item.optionsSummary.isNotEmpty)
              Text(item.optionsSummary, style: AppTextStyles.caption),
            const SizedBox(height: AppSpacing.s8),
          ],
          const Divider(),
          const SizedBox(height: AppSpacing.s8),
          _amountRow(
            'Subtotal',
            formatPeso(sale.subtotal),
            style: AppTextStyles.body.copyWith(color: AppColors.text2),
          ),
          if (discount != null) ...[
            // Sales made while the store was VAT-registered also show the
            // VAT removed, the same breakdown as the receipt.
            if (discount.vatExempt > 0) ...[
              const SizedBox(height: AppSpacing.s8),
              _amountRow(
                'Less VAT ($vatPercent%)',
                '−${formatPeso(discount.vatExempt)}',
                style: AppTextStyles.body.copyWith(color: AppColors.text2),
                amountStyle: AppTextStyles.body.copyWith(
                  color: AppColors.success,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s8),
            _amountRow(
              '${discount.type.shortLabel} discount '
                  '($seniorPwdDiscountPercent%)',
              '−${formatPeso(discount.percentAmount)}',
              style: AppTextStyles.body.copyWith(color: AppColors.text2),
              amountStyle: AppTextStyles.body.copyWith(
                color: AppColors.success,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.s8),
          _amountRow('Total', formatPeso(sale.total), style: totalStyle),
        ],
      ),
    );
  }

  List<Widget> _buildPaymentRows(Sale sale) {
    final payment = sale.payment;
    final discount = sale.discount;
    return [
      if (payment == null)
        // Sales from the very first version didn't record the payment.
        _infoRow('Payment', 'Not recorded')
      else ...[
        _infoRow('Payment', payment.method.label),
        if (payment.method == PaymentMethod.cash) ...[
          _infoRow('Cash received', formatPeso(payment.cashReceived ?? 0)),
          _infoRow('Change', formatPeso(payment.changeAmount)),
        ] else
          _infoRow('GCash ref.', payment.gcashReference ?? '—'),
      ],
      if (discount != null)
        _infoRow(
          discount.type.shortLabel,
          '${discount.customerName} · ${discount.idNumber}',
        ),
    ];
  }

  /// "Voided" / "Refunded" box: reason, when, by whom, how much.
  Widget _buildReversalCard(SaleReversal reversal, PaymentMethod? method) {
    final isVoid = reversal.type == ReversalType.voidSale;
    final amountLabel = switch ((isVoid, method)) {
      (true, _) => 'Amount voided',
      (false, PaymentMethod.cash) => 'Cash returned',
      (false, _) => 'Amount refunded',
    };
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: isVoid ? AppColors.dangerSoft : AppColors.accentSoft,
        borderRadius: AppRadius.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isVoid ? 'Voided' : 'Refunded',
            style: AppTextStyles.item.copyWith(
              color: isVoid ? AppColors.danger : AppColors.accentInk,
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          _infoRow('Reason', reversal.reasonText),
          _infoRow(
            'When',
            '${formatDate(reversal.createdAt)} · '
                '${formatTime(reversal.createdAt)}',
          ),
          _infoRow('By', reversal.cashierName ?? reversal.actor.label),
          _infoRow(amountLabel, formatPeso(reversal.amount)),
        ],
      ),
    );
  }

  Widget _buildButtons(Sale sale) {
    final canReverse = sale.status == SaleStatus.paid;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s24),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.border, width: AppSizes.borderWidth),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppButton(
            // Becomes "Reprint receipt" when printing arrives (phase 7).
            label: 'View receipt',
            icon: Icons.receipt_long_outlined,
            variant: AppButtonVariant.secondary,
            onPressed: onViewReceipt,
          ),
          if (canReverse) ...[
            const SizedBox(height: AppSpacing.s12),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Refund',
                    variant: AppButtonVariant.dangerOutline,
                    onPressed: onRefund,
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: AppButton(
                    label: 'Void order',
                    variant: AppButtonVariant.danger,
                    onPressed: onVoid,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            Row(
              children: [
                const Icon(
                  Icons.lock_outline,
                  size: AppSizes.iconSmall,
                  color: AppColors.muted,
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: Text(
                    'Void and refund need the owner PIN and a reason.',
                    style: AppTextStyles.caption,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
