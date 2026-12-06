import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/config/store_settings.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/receipt.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/screens/receipt_preview_dialog.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/currency.dart';

/// Shown after a sale is saved: the order number and, in big text, the
/// change to hand back. "View Receipt" previews the receipt, and "New Order"
/// goes back to an empty order screen.
///
/// It's a StatelessWidget because it only displays the sale it's given.
class OrderCompleteScreen extends StatelessWidget {
  /// The saved sale, so `id` (the order number) is filled in.
  final Sale sale;

  const OrderCompleteScreen({super.key, required this.sale});

  @override
  Widget build(BuildContext context) {
    final payment = sale.payment;
    final isCash = payment?.method == PaymentMethod.cash;

    final detail = isCash
        ? 'Total ${formatPeso(sale.total)} · '
              'Cash ${formatPeso(payment!.cashReceived!)}'
        : 'Total ${formatPeso(sale.total)} · Paid by GCash';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle,
                size: 96,
                color: AppColors.success,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Order #${sale.id} complete',
                style: AppTextStyles.completeTitle,
              ),
              const SizedBox(height: AppSpacing.lg),
              // For GCash there's no change to give, so we don't show it.
              if (isCash)
                Text(
                  'Change ${formatPeso(payment!.changeAmount)}',
                  style: AppTextStyles.completeChange,
                ),
              const SizedBox(height: AppSpacing.sm),
              Text(detail, style: AppTextStyles.completeDetail),
              const SizedBox(height: AppSpacing.xl),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => showReceiptPreview(
                      context: context,
                      receipt: Receipt.fromSale(sale, store: storeInfo),
                    ),
                    icon: const Icon(Icons.receipt_long),
                    label: const Text('View Receipt'),
                    style: OutlinedButton.styleFrom(
                      textStyle: AppTextStyles.chargeButton,
                      minimumSize: const Size(
                        AppSpacing.viewReceiptButtonWidth,
                        AppSpacing.chargeButtonHeight,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  FilledButton.icon(
                    // Goes back to the order screen (its cart is already
                    // empty).
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.add_shopping_cart),
                    label: const Text('New Order'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.charge,
                      foregroundColor: AppColors.onCharge,
                      textStyle: AppTextStyles.chargeButton,
                      minimumSize: const Size(
                        AppSpacing.newOrderButtonWidth,
                        AppSpacing.chargeButtonHeight,
                      ),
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
