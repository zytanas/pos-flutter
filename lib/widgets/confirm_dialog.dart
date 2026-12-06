import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/widgets/app_button.dart';

/// Asks a yes/no question before something that's hard to undo ("Delete
/// Café Latte?"). Returns true only if [confirmLabel] was tapped; Cancel or
/// tapping outside the dialog returns false.
///
/// ```dart
/// final ok = await showConfirmDialog(
///   context: context,
///   title: 'Clear this order?',
///   message: 'All items will be removed from the cart.',
///   confirmLabel: 'Clear order',
/// );
/// ```
///
/// [isDestructive] makes the confirm button red (deleting, clearing).
///
/// Dart note: `showDialog<bool>` returns a `Future<bool?>`: null when the
/// dialog is closed without a choice. `== true` turns that into a plain
/// true/false.
Future<bool> showConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool isDestructive = true,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.all(AppSpacing.s24),
      actions: [
        AppButton(
          label: cancelLabel,
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        AppButton(
          label: confirmLabel,
          variant: isDestructive
              ? AppButtonVariant.danger
              : AppButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    ),
  );
  return confirmed == true;
}
