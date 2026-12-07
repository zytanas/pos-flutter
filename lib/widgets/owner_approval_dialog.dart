import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/services/owner_pin_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/owner_pin_pad.dart';

/// Asks for the owner PIN to approve one action (a void, a refund).
/// Returns true only after the correct PIN; closing it returns false.
///
/// It asks every time, even if owner mode is unlocked, so a tablet left in
/// owner mode can't be used to void sales without the owner.
///
/// ```dart
/// final approved = await showOwnerApprovalDialog(
///   context: context,
///   pinService: pinService,
///   explanation: 'Approve void of order #0024 · ₱500.00',
///   approving: 'Void order #0024',
/// );
/// ```
///
/// [approving] goes into the activity log with any wrong PIN.
Future<bool> showOwnerApprovalDialog({
  required BuildContext context,
  required OwnerPinService pinService,
  required String explanation,
  required String approving,
  String submitLabel = 'Approve',
}) async {
  final approved = await showDialog<bool>(
    context: context,
    // Only the × closes it, so a stray tap outside doesn't lose the PIN.
    barrierDismissible: false,
    builder: (dialogContext) => Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.dialog),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s32,
          AppSpacing.s16,
          AppSpacing.s16,
          AppSpacing.s32,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: AppIconButton(
                icon: Icons.close,
                variant: AppIconButtonVariant.outlined,
                semanticLabel: 'Cancel',
                onPressed: () => Navigator.of(dialogContext).pop(false),
              ),
            ),
            Padding(
              // Balances the × button's side, so the pad is centered.
              padding: const EdgeInsets.only(right: AppSpacing.s16),
              child: OwnerPinPad(
                pinService: pinService,
                explanation: explanation,
                submitLabel: submitLabel,
                allowSetup: false,
                approving: approving,
                onSuccess: () => Navigator.of(dialogContext).pop(true),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return approved == true;
}
