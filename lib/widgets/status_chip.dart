import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// The kinds of status chip, each with its label and colors.
///
/// Dart note: this is an "enhanced enum": each value carries its own data
/// (label and colors), passed to the `const StatusChipType(...)`
/// constructor below. So `StatusChipType.paid.label` is 'Paid'.
enum StatusChipType {
  paid('Paid', AppColors.successSoft, AppColors.success),
  voided('Voided', AppColors.dangerSoft, AppColors.danger),
  refunded('Refunded', AppColors.accentSoft, AppColors.accentInk),
  cash('Cash', AppColors.border, AppColors.text2),
  gcash('GCash', AppColors.infoSoft, AppColors.info),
  soldOut('Sold out', AppColors.dangerSoft, AppColors.danger);

  const StatusChipType(this.label, this.background, this.foreground);

  final String label;
  final Color background;
  final Color foreground;

  /// The chip for a sale's status: Paid, Voided or Refunded.
  static StatusChipType forSaleStatus(SaleStatus status) {
    return switch (status) {
      SaleStatus.paid => paid,
      SaleStatus.voided => voided,
      SaleStatus.refunded => refunded,
    };
  }
}

/// Small colored label: "Paid", "Voided", "GCash", "Sold out"...
class StatusChip extends StatelessWidget {
  final StatusChipType type;

  const StatusChip({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s8,
        vertical: AppSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: type.background,
        borderRadius: AppRadius.chip,
      ),
      child: Text(
        type.label,
        style: AppTextStyles.label.copyWith(color: type.foreground),
      ),
    );
  }
}
