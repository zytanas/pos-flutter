import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/config/store_settings.dart';
import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/receipt.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/services/receipt_formatter.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/utils/date_time_format.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/receipt_paper.dart';

/// Shown after a sale is saved ("Order complete + receipt.png").
///
/// Left: a check mark, the order number, how it was paid and, in big
/// numbers, the change to hand back. Right: the receipt exactly as it will
/// print on 58mm paper. "New order" goes back to an empty order screen.
///
/// It's pushed on top of the app shell, so it covers the navigation rail
/// and the cashier can't wander off before starting the next order.
///
/// It's a StatelessWidget because it only displays the sale it's given.
class OrderCompleteScreen extends StatelessWidget {
  /// The saved sale, so `id` (the order number) is filled in.
  final Sale sale;

  const OrderCompleteScreen({super.key, required this.sale});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _Summary(sale: sale)),
            _ReceiptPanel(sale: sale),
          ],
        ),
      ),
    );
  }
}

/// The left side: check mark, title, payment line, summary card, buttons.
class _Summary extends StatelessWidget {
  final Sale sale;

  const _Summary({required this.sale});

  /// "Paid with cash · 10:43 AM · Senior discount applied".
  ///
  /// Dart note: inside `[...]` you can use `if` to leave an entry out, like
  /// the `if` in the Column children below. `join` glues the parts with
  /// " · " (like JS `array.join`).
  String get _paymentLine {
    final payment = sale.payment;
    final discount = sale.discount;
    return [
      // Very old sales (database version 1) have no payment saved.
      if (payment != null)
        switch (payment.method) {
          PaymentMethod.cash => 'Paid with cash',
          PaymentMethod.gcash => 'Paid with GCash',
        },
      formatTime(sale.createdAt),
      // Short wording ("Senior", not "Senior Citizen") so the line fits
      // on one row, as in the design.
      if (discount != null)
        switch (discount.type) {
          DiscountType.seniorCitizen => 'Senior discount applied',
          DiscountType.pwd => 'PWD discount applied',
        },
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    // Center + SingleChildScrollView: centered when it fits (always, at
    // 1280×800), scrollable instead of overflowing on a smaller screen.
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.s32),
        child: SizedBox(
          width: AppSizes.completeContentWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _SuccessBadge(),
              const SizedBox(height: AppSpacing.s24),
              Text(
                'Order #${sale.id} complete',
                style: AppTextStyles.completeTitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                _paymentLine,
                style: AppTextStyles.completeDetail,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.s24),
              _AmountCard(sale: sale),
              const SizedBox(height: AppSpacing.s24),
              Row(
                children: [
                  const Expanded(
                    child: AppButton(
                      label: 'Print receipt',
                      icon: Icons.print_outlined,
                      size: AppButtonSize.large,
                      // Printing comes in phase 7; until then the receipt
                      // on the right is a preview only.
                      onPressed: null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: AppButton(
                      label: 'New order',
                      variant: AppButtonVariant.charge,
                      size: AppButtonSize.large,
                      // Goes back to the order screen (its cart is already
                      // empty).
                      onPressed: () => Navigator.of(context).pop(),
                    ),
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

/// The green circle with a check mark.
class _SuccessBadge extends StatelessWidget {
  const _SuccessBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSizes.successBadge,
      height: AppSizes.successBadge,
      decoration: const BoxDecoration(
        color: AppColors.successSoft,
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.check_rounded,
        size: AppSizes.successIcon,
        color: AppColors.success,
      ),
    );
  }
}

/// The white card: the big number on top, two smaller facts below.
///
/// Cash: "Change due" big, then Total paid and Cash received.
/// GCash: there's no change, so "Total paid" is the big number, then the
/// method and the GCash reference number.
class _AmountCard extends StatelessWidget {
  final Sale sale;

  const _AmountCard({required this.sale});

  @override
  Widget build(BuildContext context) {
    final payment = sale.payment;

    // Dart note: a *record* `(a, b, c)` groups a few values without
    // writing a class, a bit like returning `[a, b, c]` in JS but with
    // each position keeping its own type. Here we pick what the card shows.
    //
    // `payment?.cashReceived` is null for GCash (and for very old sales).
    // The pattern `final int cash` only matches an actual number, and
    // names it `cash` for that branch.
    final (
      String bigLabel,
      int bigAmount,
      List<(String, String)> facts,
    ) = switch (payment?.cashReceived) {
      final int cash => (
        'Change due',
        payment!.changeAmount,
        [
          ('Total paid', formatPeso(sale.total)),
          ('Cash received', formatPeso(cash)),
        ],
      ),
      null => (
        'Total paid',
        sale.total,
        [
          ('Paid with', payment?.method.label ?? '—'),
          ('Reference no.', payment?.gcashReference ?? '—'),
        ],
      ),
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.card,
        border: Border.all(
          color: AppColors.border,
          width: AppSizes.borderWidth,
        ),
      ),
      child: Column(
        children: [
          Text(
            bigLabel,
            style: AppTextStyles.item.copyWith(color: AppColors.text2),
          ),
          const SizedBox(height: AppSpacing.s4),
          // FittedBox shrinks the amount only if it's too wide for the card
          // (e.g. ₱9,999,999.00); normal amounts keep their full size.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(formatPeso(bigAmount), style: AppTextStyles.changeDue),
          ),
          const SizedBox(height: AppSpacing.s24),
          const Divider(
            height: AppSizes.borderWidth,
            thickness: AppSizes.borderWidth,
            color: AppColors.border,
          ),
          const SizedBox(height: AppSpacing.s16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (label, value) in facts)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: AppTextStyles.completeDetail),
                      const SizedBox(height: AppSpacing.s4),
                      Text(value, style: AppTextStyles.item.tabular),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The right side: "Receipt preview · 58mm" and the receipt itself, which
/// scrolls when the order is long.
class _ReceiptPanel extends StatelessWidget {
  final Sale sale;

  const _ReceiptPanel({required this.sale});

  @override
  Widget build(BuildContext context) {
    final receiptText = const ReceiptFormatter().format(
      Receipt.fromSale(sale, store: storeInfo),
    );

    return Container(
      width: AppSizes.receiptPanelWidth,
      color: AppColors.receiptBackdrop,
      child: Column(
        children: [
          const SizedBox(height: AppSpacing.s32),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.receipt_long_outlined,
                size: AppSizes.icon,
                color: AppColors.text2,
              ),
              const SizedBox(width: AppSpacing.s8),
              Text(
                'Receipt preview · 58mm',
                style: AppTextStyles.item.copyWith(color: AppColors.text2),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s16),
          Expanded(
            child: SingleChildScrollView(
              // Bottom/side padding leaves room for the paper's shadow.
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s24,
                0,
                AppSpacing.s24,
                AppSpacing.s32,
              ),
              child: Center(child: ReceiptPaper(text: receiptText)),
            ),
          ),
        ],
      ),
    );
  }
}
