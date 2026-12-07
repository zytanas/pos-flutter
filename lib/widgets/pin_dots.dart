import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// One dot per possible digit: filled for each digit typed, outlined for
/// the rest. The digits themselves are never shown.
class PinDots extends StatelessWidget {
  /// Most digits a PIN can have; also the number of dots.
  static const int maxLength = 6;

  /// Fewest digits a PIN can have.
  static const int minLength = 4;

  final int length;

  const PinDots({super.key, required this.length});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$length digits entered',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < maxLength; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.s12),
            Container(
              width: AppSizes.pinDot,
              height: AppSizes.pinDot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < length ? AppColors.ink : AppColors.surface,
                border: Border.all(
                  color: i < length ? AppColors.ink : AppColors.borderStrong,
                  width: AppSizes.borderWidth,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The parts every PIN pad shares: icon, heading, explanation, dots, room
/// for an error, the number keypad and the main button. The pads
/// (OwnerPinPad, NewPinPad, the lock screen's) decide what they say and do.
class PinPadLayout extends StatelessWidget {
  final IconData icon;
  final String heading;
  final String explanation;
  final int length;
  final String? error;
  final Widget keypad;
  final Widget button;

  /// Shown under the button, e.g. "Forgot PIN?".
  final Widget? footer;

  const PinPadLayout({
    super.key,
    this.icon = Icons.lock_outline,
    required this.heading,
    required this.explanation,
    required this.length,
    required this.error,
    required this.keypad,
    required this.button,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppSizes.pinPadWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.s16),
            decoration: const BoxDecoration(
              color: AppColors.tile,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: AppSizes.iconXLarge, color: AppColors.ink),
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(
            heading,
            textAlign: TextAlign.center,
            style: AppTextStyles.heading,
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            explanation,
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.s24),
          PinDots(length: length),
          // Room for a 2-line message, kept even when empty so the keypad
          // doesn't jump up and down.
          SizedBox(
            height: AppSizes.pinMessageHeight,
            child: Center(
              child: Text(
                error ?? '',
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(color: AppColors.danger),
              ),
            ),
          ),
          keypad,
          const SizedBox(height: AppSpacing.s16),
          SizedBox(width: double.infinity, child: button),
          ?footer,
        ],
      ),
    );
  }
}
