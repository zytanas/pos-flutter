import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// The amber "🔒 Owner mode" pill from Menu management.png, shown on
/// owner-only pages while the owner PIN is unlocked. It's a reminder to tap
/// Lock before handing the tablet back to a cashier.
class OwnerModeBadge extends StatelessWidget {
  const OwnerModeBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppSizes.ownerBadgeHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: AppRadius.pill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.lock_outline,
            size: AppSizes.iconSmall,
            color: AppColors.accentInk,
          ),
          const SizedBox(width: AppSpacing.s8),
          Text(
            'Owner mode',
            style: AppTextStyles.item.copyWith(color: AppColors.accentInk),
          ),
        ],
      ),
    );
  }
}
