import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// Shows receipt text the way it will look on thermal paper: a narrow,
/// off-white strip with monospace print.
///
/// [text] should come from `ReceiptFormatter`, so the preview matches the
/// printed receipt character for character. The paper is exactly as wide
/// as the longest line (32 characters on 58mm paper), not a fixed width.
class ReceiptPaper extends StatelessWidget {
  final String text;

  const ReceiptPaper({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.receiptPaperPadding),
      decoration: BoxDecoration(
        color: AppColors.receiptPaper,
        // A soft shadow lifts the "paper" off the dialog background.
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        text,
        style: AppTextStyles.receipt,
        // Never wrap: the formatter already broke the lines at 32
        // characters. Letting Flutter wrap too would ruin the alignment.
        softWrap: false,
      ),
    );
  }
}
