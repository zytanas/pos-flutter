import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/services/staff_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';
import 'package:pos_flutter/widgets/new_pin_pad.dart';
import 'package:pos_flutter/widgets/owner_pin_pad.dart';
import 'package:pos_flutter/widgets/recovery_code_view.dart';

/// "Forgot PIN?" on the lock screen, for the owner:
/// 1. type the recovery code,
/// 2. choose a new owner PIN (twice),
/// 3. write down the NEW recovery code (the old one stops working).
///
/// Returns the new PIN, so the lock screen can sign the owner in with it,
/// or null if the dialog was closed before the end.
Future<String?> showOwnerRecoveryDialog({
  required BuildContext context,
  required StaffService staffService,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.dialog),
      child: _OwnerRecoveryFlow(staffService: staffService),
    ),
  );
}

enum _RecoveryStep { enterCode, choosePin, showNewCode }

class _OwnerRecoveryFlow extends StatefulWidget {
  final StaffService staffService;

  const _OwnerRecoveryFlow({required this.staffService});

  @override
  State<_OwnerRecoveryFlow> createState() => _OwnerRecoveryFlowState();
}

class _OwnerRecoveryFlowState extends State<_OwnerRecoveryFlow> {
  final _codeController = TextEditingController();
  _RecoveryStep _step = _RecoveryStep.enterCode;
  String? _codeError;
  bool _busy = false;

  /// Set on the last step.
  String? _newPin;
  String? _newCode;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _checkCode() async {
    setState(() => _busy = true);
    final service = widget.staffService;
    try {
      final result = await service.checkRecoveryCode(_codeController.text);
      if (!mounted) return;
      setState(() {
        if (result == PinCheckResult.correct) {
          _step = _RecoveryStep.choosePin;
          _codeError = null;
        } else if (result == PinCheckResult.lockedOut) {
          _codeError = wrongPinMessage(service.lockoutRemaining);
        } else {
          _codeError = service.lockoutRemaining != null
              ? wrongPinMessage(service.lockoutRemaining)
              : "That code doesn't match. Check it and try again.";
        }
      });
    } catch (error, stackTrace) {
      debugPrint('Recovery code: $error\n$stackTrace');
      if (mounted) {
        setState(() => _codeError = 'Could not check the code. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// NewPinPad calls this with the confirmed PIN. Throwing shows the pad's
  /// failure message.
  Future<void> _savePin(String pin) async {
    final newCode = await widget.staffService.recoverOwnerPin(
      code: _codeController.text,
      newPin: pin,
    );
    if (newCode == null) throw StateError('Recovery code was refused.');
    if (!mounted) return;
    setState(() {
      _newPin = pin;
      _newCode = newCode;
      _step = _RecoveryStep.showNewCode;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Dart note: a `switch` expression picks one value per case, like a
    // lookup table.
    final Widget content = switch (_step) {
      _RecoveryStep.enterCode => _buildCodeStep(),
      _RecoveryStep.choosePin => NewPinPad(
        heading: 'Choose a new owner PIN',
        explanation: '4 to 6 digits. Your old PIN stops working.',
        onChosen: _savePin,
      ),
      _RecoveryStep.showNewCode => RecoveryCodeView(
        code: _newCode!,
        onDone: () => Navigator.of(context).pop(_newPin),
      ),
    };

    return SingleChildScrollView(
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
            // No × on the last step: the new code must be seen.
            child: _step == _RecoveryStep.showNewCode
                ? const SizedBox(height: AppSizes.iconButton)
                : AppIconButton(
                    icon: Icons.close,
                    variant: AppIconButtonVariant.outlined,
                    semanticLabel: 'Cancel',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.s16),
            child: content,
          ),
        ],
      ),
    );
  }

  Widget _buildCodeStep() {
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
                color: AppColors.tile,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.key_outlined,
                size: AppSizes.iconXLarge,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          Text(
            'Forgot the owner PIN?',
            textAlign: TextAlign.center,
            style: AppTextStyles.heading,
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            'Type the recovery code you wrote down when the owner PIN was '
            'set. Dashes and capitals don\'t matter.',
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: AppSpacing.s24),
          AppTextField(
            label: 'Recovery code',
            controller: _codeController,
            hintText: 'XXXX-XXXX-XXXX',
            errorText: _codeError,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() => _codeError = null),
            onSubmitted: (_) {
              if (!_busy) _checkCode();
            },
          ),
          const SizedBox(height: AppSpacing.s24),
          AppButton(
            label: _busy ? 'Checking…' : 'Continue',
            size: AppButtonSize.large,
            onPressed: _busy || _codeController.text.trim().isEmpty
                ? null
                : _checkCode,
          ),
        ],
      ),
    );
  }
}
