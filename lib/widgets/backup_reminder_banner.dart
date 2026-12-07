import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/section_card.dart';

/// The amber "time to back up" note at the top of the Order screen, shown
/// after a week without a backup (BackupService.reminderDue).
///
/// ```
/// ┌──────────────────────────────────────────────────────────────┐
/// │ ⚠ Last backup was 9 days ago. The owner can back up in       │
/// │   Settings → Backup & restore.                          [×]  │
/// └──────────────────────────────────────────────────────────────┘
/// ```
class BackupReminderBanner extends StatelessWidget {
  /// Days since the last backup, or null if there has never been one.
  final int? daysSinceBackup;

  /// Hides it until the app is opened again.
  final VoidCallback onDismiss;

  const BackupReminderBanner({
    super.key,
    required this.daysSinceBackup,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final days = daysSinceBackup;
    final first = days == null
        ? 'No backup yet.'
        : 'Last backup was $days days ago.';
    return SectionCard(
      color: AppColors.accentSoft,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.s16,
        AppSpacing.s8,
        AppSpacing.s8,
        AppSpacing.s8,
      ),
      child: Row(
        children: [
          const Icon(Icons.backup_outlined, color: AppColors.accentInk),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Text(
              '$first The owner can back up in Settings → Backup & restore.',
              style: AppTextStyles.body.copyWith(color: AppColors.accentInk),
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          AppIconButton(
            icon: Icons.close,
            semanticLabel: 'Hide backup reminder',
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}
