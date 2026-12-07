import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_button.dart';

/// Shows the owner's new recovery code, once:
///
/// ```
///        Write down your recovery code
///   If you forget the owner PIN, this code lets you
///   set a new one. It won't be shown again.
///          ┌──────────────────────┐
///          │    7KQ4-M9TX-3WPA    │
///          └──────────────────────┘
///   [✓] I wrote it down and keep it somewhere safe
///   [               Done               ]
/// ```
///
/// Done stays disabled until the box is ticked, so the code isn't skipped
/// by accident.
class RecoveryCodeView extends StatefulWidget {
  final String code;
  final VoidCallback onDone;

  const RecoveryCodeView({super.key, required this.code, required this.onDone});

  @override
  State<RecoveryCodeView> createState() => _RecoveryCodeViewState();
}

class _RecoveryCodeViewState extends State<RecoveryCodeView> {
  bool _wroteItDown = false;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppSizes.recoveryCodeWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.s16),
              decoration: const BoxDecoration(
                color: AppColors.accentSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.key_outlined,
                size: AppSizes.iconXLarge,
                color: AppColors.accentInk,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(
            'Write down your recovery code',
            textAlign: TextAlign.center,
            style: AppTextStyles.heading,
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            'If you forget the owner PIN, this code lets you set a new one. '
            'It won\'t be shown again. Keep it away from the counter.',
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.s24),
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s16),
            decoration: BoxDecoration(
              color: AppColors.tile,
              borderRadius: AppRadius.card,
              border: Border.all(color: AppColors.borderStrong),
            ),
            child: SelectableText(
              widget.code,
              textAlign: TextAlign.center,
              style: AppTextStyles.recoveryCode,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          // The whole row ticks the box, a big target.
          InkWell(
            onTap: () => setState(() => _wroteItDown = !_wroteItDown),
            borderRadius: AppRadius.input,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSizes.buttonLarge,
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: _wroteItDown,
                    activeColor: AppColors.ink,
                    onChanged: (value) =>
                        setState(() => _wroteItDown = value ?? false),
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: Text(
                      'I wrote it down and keep it somewhere safe',
                      style: AppTextStyles.item,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          AppButton(
            label: 'Done',
            size: AppButtonSize.large,
            onPressed: _wroteItDown ? widget.onDone : null,
          ),
        ],
      ),
    );
  }
}

/// [RecoveryCodeView] in a dialog that can only be closed with Done.
Future<void> showRecoveryCodeDialog(BuildContext context, String code) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.dialog),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.s32),
        child: RecoveryCodeView(
          code: code,
          onDone: () => Navigator.of(dialogContext).pop(),
        ),
      ),
    ),
  );
}
