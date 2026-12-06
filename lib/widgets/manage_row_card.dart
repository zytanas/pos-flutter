import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';

/// The white, outlined, tappable card behind each row in Menu management's
/// lists (items and add-ons). The one open in the side panel is amber.
///
/// Flutter note: Material paints the card (color, rounded border) and
/// InkWell makes it tappable with a ripple. Buttons, switches and drag
/// handles inside [child] still get their own taps and drags first.
class ManageRowCard extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;

  /// True while this row is open in the side panel.
  final bool isSelected;

  const ManageRowCard({
    super.key,
    required this.child,
    required this.onTap,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: isSelected,
      child: Material(
        color: isSelected ? AppColors.accentSoft : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.card,
          side: BorderSide(
            color: isSelected ? AppColors.accent : AppColors.border,
            width: AppSizes.borderWidth,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppSizes.manageItemRowHeight,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s8,
              vertical: AppSpacing.s12,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
