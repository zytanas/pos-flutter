import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_elevation.dart';
import 'package:pos_flutter/theme/app_motion.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';

/// On/off switch: a pill track with a white thumb that slides across.
///
/// On is ink by default (Senior/PWD discount). Menu management uses
/// `activeColor: AppColors.success` for "Available".
/// Pass `onChanged: null` to disable it.
class AppSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color activeColor;

  /// What screen readers say, e.g. "Senior / PWD discount".
  final String? semanticLabel;

  const AppSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor = AppColors.ink,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final isEnabled = onChanged != null;
    const thumbSize = AppSizes.switchHeight - AppSizes.switchThumbInset * 2;

    return Semantics(
      toggled: value,
      enabled: isEnabled,
      label: semanticLabel,
      child: GestureDetector(
        // `opaque` makes the padding around the track tappable too, so the
        // tap area is a comfortable 44px tall although the track is 28px.
        behavior: HitTestBehavior.opaque,
        onTap: isEnabled ? () => onChanged!(!value) : null,
        child: Opacity(
          opacity: isEnabled ? 1 : AppOpacity.disabled,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: (AppSizes.iconButton - AppSizes.switchHeight) / 2,
            ),
            child: AnimatedContainer(
              duration: AppMotion.fast,
              width: AppSizes.switchWidth,
              height: AppSizes.switchHeight,
              padding: const EdgeInsets.all(AppSizes.switchThumbInset),
              decoration: BoxDecoration(
                color: value ? activeColor : AppColors.borderStrong,
                borderRadius: AppRadius.pill,
              ),
              child: AnimatedAlign(
                duration: AppMotion.fast,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: thumbSize,
                  height: thumbSize,
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                    boxShadow: AppElevation.raised,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
