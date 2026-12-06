import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// A stand-in page for a section that a later phase builds, e.g.
/// "Sales history, coming in phase 8". Uses the same page title position
/// as the real screens, so switching sections doesn't make the layout jump.
class PlaceholderScreen extends StatelessWidget {
  final String title;
  final IconData icon;

  /// The roadmap phase that builds this section (see CLAUDE.md).
  final int phase;

  /// Shown at the right of the title row, e.g. the "Owner mode" badge.
  final Widget? trailing;

  const PlaceholderScreen({
    super.key,
    required this.title,
    required this.icon,
    required this.phase,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: AppTextStyles.title)),
                // Dart note: `?trailing` adds it to the list only if it is
                // not null (a "null-aware element").
                ?trailing,
              ],
            ),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.s24),
                      decoration: const BoxDecoration(
                        color: AppColors.tile,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icon,
                        size: AppSizes.iconXLarge,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s16),
                    Text(title, style: AppTextStyles.heading),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      'Coming in phase $phase',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
