import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/services/staff_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/owner_pin_pad.dart';

/// Shown in place of an owner-only section (Menu, Reports, Settings) while
/// a cashier is signed in, until the owner PIN is entered. Success calls
/// [onUnlocked], and the app shell switches on owner mode. (When the owner
/// is signed in, the sections open without it.)
///
/// The keypad and PIN logic live in OwnerPinPad (shared with the approval
/// dialog for voids and refunds); this screen adds the section title.
class OwnerPinScreen extends StatelessWidget {
  final StaffService staffService;

  /// The section's title, e.g. "Menu management", shown where the real
  /// page's title will be.
  final String title;

  final VoidCallback onUnlocked;

  const OwnerPinScreen({
    super.key,
    required this.staffService,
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
                      staffService: staffService,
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
