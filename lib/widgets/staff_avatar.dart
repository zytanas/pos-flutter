import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// A round badge with the first letter of a staff member's name. Amber for
/// the owner, grey for cashiers, so the owner is easy to spot in lists.
class StaffAvatar extends StatelessWidget {
  final String name;
  final bool isOwner;
  final double size;

  const StaffAvatar({
    super.key,
    required this.name,
    required this.isOwner,
    this.size = AppSizes.avatar,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isOwner ? AppColors.accent : AppColors.tile,
      ),
      child: ExcludeSemantics(
        child: Text(
          initial,
          style: AppTextStyles.label.copyWith(color: AppColors.ink),
        ),
      ),
    );
  }
}
