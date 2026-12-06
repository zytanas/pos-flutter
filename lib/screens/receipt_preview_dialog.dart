import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/receipt.dart';
import 'package:pos_flutter/services/receipt_formatter.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/receipt_paper.dart';

/// Opens a dialog showing [receipt] as it will be printed.
/// Nothing is printed yet (that's phase 4).
Future<void> showReceiptPreview({
  required BuildContext context,
  required Receipt receipt,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => ReceiptPreviewDialog(receipt: receipt),
  );
}

class ReceiptPreviewDialog extends StatelessWidget {
  final Receipt receipt;

  const ReceiptPreviewDialog({super.key, required this.receipt});

  @override
  Widget build(BuildContext context) {
    final text = const ReceiptFormatter().format(receipt);

    return Dialog(
      backgroundColor: AppColors.background,
      insetPadding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Text(
              'Receipt — Order #${receipt.orderNumber}',
              style: AppTextStyles.dialogTitle,
            ),
          ),
          // The receipt is taller than the screen for big orders, so it
          // scrolls. Flexible lets it take only the height that's left.
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.sm,
              ),
              child: ReceiptPaper(text: text),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                textStyle: AppTextStyles.button,
                minimumSize: const Size(200, AppSpacing.minTapTarget),
              ),
              child: const Text('Close'),
            ),
          ),
        ],
      ),
    );
  }
}
