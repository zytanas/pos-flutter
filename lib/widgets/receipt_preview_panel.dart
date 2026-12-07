import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/app_settings.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/receipt_paper.dart';

/// A grey side panel with "Receipt preview · 58mm" and the receipt paper,
/// which scrolls when the receipt is long.
///
/// Used on the Order complete screen and in Settings → Receipt. [text]
/// should come from `formatReceipt`, so the preview matches the print.
///
/// 80mm receipts are wider than the panel; they are scaled down a little
/// to fit, so the whole line is always visible.
class ReceiptPreviewPanel extends StatelessWidget {
  final String text;
  final PaperWidth paperWidth;
  final double width;

  const ReceiptPreviewPanel({
    super.key,
    required this.text,
    required this.paperWidth,
    this.width = AppSizes.receiptPanelWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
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
                'Receipt preview · ${paperWidth.label}',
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
              // Flutter note: FittedBox with `scaleDown` shrinks its child
              // only when it doesn't fit (never enlarges it), like CSS
              // `object-fit: scale-down`.
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ReceiptPaper(text: text),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
