import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/config/store_settings.dart';
import 'package:pos_flutter/models/receipt.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/services/receipt_formatter.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/receipt_paper.dart';

/// Opens the receipt of a saved [sale] in a dialog, exactly as it prints on
/// 58mm paper (the same preview as the Order complete screen).
///
/// Used by "View receipt" in Sales history. In phase 7 that button becomes
/// "Reprint" and sends the same text to the printer.
Future<void> showReceiptPreviewDialog(BuildContext context, Sale sale) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _ReceiptPreviewDialog(sale: sale),
  );
}

class _ReceiptPreviewDialog extends StatelessWidget {
  final Sale sale;

  const _ReceiptPreviewDialog({required this.sale});

  @override
  Widget build(BuildContext context) {
    final receiptText = const ReceiptFormatter().format(
      Receipt.fromSale(sale, store: storeInfo),
    );

    // Flutter note: Dialog is an empty dialog frame (rounded, over a dark
    // scrim); we fill it in ourselves instead of using AlertDialog's
    // title/content/actions layout.
    return Dialog(
      backgroundColor: AppColors.receiptBackdrop,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.dialog),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s24,
                AppSpacing.s16,
                AppSpacing.s16,
                AppSpacing.s16,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.receipt_long_outlined,
                    size: AppSizes.icon,
                    color: AppColors.text2,
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: Text(
                      'Receipt preview · 58mm',
                      style: AppTextStyles.item.copyWith(
                        color: AppColors.text2,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s16),
                  AppIconButton(
                    icon: Icons.close,
                    variant: AppIconButtonVariant.outlined,
                    semanticLabel: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            // On screen only (not part of the printed text): a voided or
            // refunded order's slip is no longer valid.
            if (sale.status != SaleStatus.paid)
              Container(
                margin: const EdgeInsets.fromLTRB(
                  AppSpacing.s24,
                  0,
                  AppSpacing.s24,
                  AppSpacing.s16,
                ),
                padding: const EdgeInsets.all(AppSpacing.s12),
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft,
                  borderRadius: AppRadius.input,
                ),
                child: Text(
                  'This order was ${sale.status.label.toLowerCase()}. '
                  'Its receipt is shown for reference only.',
                  style: AppTextStyles.body.copyWith(color: AppColors.danger),
                ),
              ),
            Flexible(
              child: SingleChildScrollView(
                // Room around the paper for its shadow.
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s24,
                  0,
                  AppSpacing.s24,
                  AppSpacing.s24,
                ),
                child: Center(child: ReceiptPaper(text: receiptText)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
