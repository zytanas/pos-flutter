import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/staff_member.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';
import 'package:pos_flutter/widgets/app_text_field.dart';
import 'package:pos_flutter/widgets/new_pin_pad.dart';
import 'package:pos_flutter/widgets/recovery_code_view.dart';

/// The dialogs of Settings → Staff & PINs.

/// Asks for a staff member's name ("Add cashier", "Rename Ana").
/// [validate] returns why a name can't be used (StaffService.nameError),
/// or null. Returns the name, or null if cancelled.
Future<String?> showStaffNameDialog({
  required BuildContext context,
  required String title,
  required String submitLabel,
  required Future<String?> Function(String name) validate,
  String initialName = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => _StaffNameDialog(
      title: title,
      submitLabel: submitLabel,
      validate: validate,
      initialName: initialName,
    ),
  );
}

class _StaffNameDialog extends StatefulWidget {
  final String title;
  final String submitLabel;
  final Future<String?> Function(String name) validate;
  final String initialName;

  const _StaffNameDialog({
    required this.title,
    required this.submitLabel,
    required this.validate,
    required this.initialName,
  });

  @override
  State<_StaffNameDialog> createState() => _StaffNameDialogState();
}

class _StaffNameDialogState extends State<_StaffNameDialog> {
  late final _controller = TextEditingController(text: widget.initialName);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final error = await widget.validate(_controller.text);
    if (!mounted) return;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.dialog),
      child: SizedBox(
        width: AppSizes.categoryDialogWidth,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.title, style: AppTextStyles.heading),
              const SizedBox(height: AppSpacing.s16),
              AppTextField(
                label: 'Name',
                controller: _controller,
                errorText: _error,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: AppSpacing.s24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton(
                    label: 'Cancel',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  AppButton(
                    label: widget.submitLabel,
                    onPressed: _controller.text.trim().isEmpty ? null : _submit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Choosing a new PIN in a dialog (new cashier, reset a cashier's PIN,
/// change the owner PIN). [save] hashes and saves it; for the owner it
/// returns the new recovery code, which the dialog then shows before
/// closing. Returns true once saved, false if cancelled.
Future<bool> showNewPinDialog({
  required BuildContext context,
  required String heading,
  required String explanation,
  required Future<String?> Function(String pin) save,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) =>
        _NewPinDialog(heading: heading, explanation: explanation, save: save),
  );
  return saved == true;
}

class _NewPinDialog extends StatefulWidget {
  final String heading;
  final String explanation;
  final Future<String?> Function(String pin) save;

  const _NewPinDialog({
    required this.heading,
    required this.explanation,
    required this.save,
  });

  @override
  State<_NewPinDialog> createState() => _NewPinDialogState();
}

class _NewPinDialogState extends State<_NewPinDialog> {
  /// The owner's new recovery code, once the PIN is saved.
  String? _code;

  Future<void> _onChosen(String pin) async {
    final code = await widget.save(pin);
    if (!mounted) return;
    if (code == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _code = code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = _code;
    return Dialog(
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
              // No × once the PIN is saved: the new code must be seen.
              child: code != null
                  ? const SizedBox(height: AppSizes.iconButton)
                  : AppIconButton(
                      icon: Icons.close,
                      variant: AppIconButtonVariant.outlined,
                      semanticLabel: 'Cancel',
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.s16),
              child: code == null
                  ? NewPinPad(
                      heading: widget.heading,
                      explanation: widget.explanation,
                      onChosen: _onChosen,
                    )
                  : RecoveryCodeView(
                      code: code,
                      onDone: () => Navigator.of(context).pop(true),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Owner", "Cashier", or "Cashier · Inactive".
String staffRoleLabel(StaffMember member) {
  if (member.isOwner) return 'Owner';
  return member.isActive ? 'Cashier' : 'Cashier · Inactive';
}
