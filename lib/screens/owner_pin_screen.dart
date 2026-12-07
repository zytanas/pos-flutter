import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/services/owner_pin_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/owner_pin_pad.dart';

/// Shown in place of an owner-only section (Menu, Reports, Settings) until
/// the owner PIN is entered.
///
/// The first time, it asks the owner to choose a 4–6 digit PIN and type it
/// twice. After that it asks for the PIN. Either way, success calls
/// [onUnlocked], and the app shell switches on owner mode.
///
/// The keypad and PIN logic live in OwnerPinPad (shared with the approval
/// dialog for voids and refunds); this screen adds the section title.
class OwnerPinScreen extends StatelessWidget {
  final OwnerPinService pinService;

  /// The section's title, e.g. "Menu management", shown where the real
  /// page's title will be.
  final String title;

  final VoidCallback onUnlocked;

  const OwnerPinScreen({
    super.key,
    required this.pinService,
    required this.title,
    required this.onUnlocked,
  });

  @override
  Widget build(BuildContext context) {
    // White, like the order screen: the grey keypad keys would almost
    // disappear on the grey app background.
    return ColoredBox(
      color: AppColors.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.title),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: OwnerPinPad(
                      pinService: pinService,
                      explanation: '$title is for the owner only.',
                      onSuccess: onUnlocked,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
