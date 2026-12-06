import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_icon_button.dart';

/// The frame of a side panel for editing one thing (Menu management.png,
/// right): title and × at the top, the fields in the middle (they scroll),
/// and Delete / Save fixed at the bottom.
///
/// ```
///  Edit item                    [×]
///  ...children...
///  [Delete]        [Save changes]
/// ```
///
/// Used by the Edit item and Edit add-on panels; each fills in [children].
class EditPanel extends StatelessWidget {
  final String title;
  final VoidCallback onClose;

  /// The fields, top to bottom.
  final List<Widget> children;

  /// "Save changes", "Add to menu"...
  final String saveLabel;
  final VoidCallback onSave;

  /// Shows "Saving…" and disables both buttons.
  final bool isSaving;

  /// Null hides the Delete button (e.g. for something not saved yet).
  final VoidCallback? onDelete;

  const EditPanel({
    super.key,
    required this.title,
    required this.onClose,
    required this.children,
    required this.saveLabel,
    required this.onSave,
    required this.isSaving,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    // The Android keyboard covers the bottom of the screen (the app doesn't
    // shrink for it), so lift the panel above it: the field being typed in
    // and the Save button stay visible.
    final keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;
    final onDelete = this.onDelete;

    return Container(
      width: AppSizes.editPanelWidth,
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(
          left: BorderSide(
            color: AppColors.border,
            width: AppSizes.borderWidth,
          ),
        ),
      ),
      padding: EdgeInsets.only(bottom: keyboardHeight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s24,
              AppSpacing.s24,
              AppSpacing.s16,
              AppSpacing.s16,
            ),
            child: Row(
              children: [
                Expanded(child: Text(title, style: AppTextStyles.title)),
                AppIconButton(
                  icon: Icons.close,
                  variant: AppIconButtonVariant.outlined,
                  semanticLabel: 'Close',
                  onPressed: onClose,
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s24,
                AppSpacing.s8,
                AppSpacing.s24,
                AppSpacing.s24,
              ),
              children: children,
            ),
          ),
          Container(
            padding: const EdgeInsets.all(AppSpacing.s24),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: AppColors.border,
                  width: AppSizes.borderWidth,
                ),
              ),
            ),
            child: Row(
              children: [
                if (onDelete != null) ...[
                  AppButton(
                    label: 'Delete',
                    variant: AppButtonVariant.danger,
                    size: AppButtonSize.large,
                    onPressed: isSaving ? null : onDelete,
                  ),
                  const SizedBox(width: AppSpacing.s12),
                ],
                Expanded(
                  child: AppButton(
                    label: isSaving ? 'Saving…' : saveLabel,
                    size: AppButtonSize.large,
                    onPressed: isSaving ? null : onSave,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
