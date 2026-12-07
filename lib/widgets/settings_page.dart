import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/app_switch.dart';
import 'package:pos_flutter/widgets/owner_mode_badge.dart';
import 'package:pos_flutter/widgets/section_card.dart';

/// The frame of one Settings section (the right side of Settings):
///
/// ```
/// Store info                                   [🔒 Owner mode]
/// Printed at the top of every receipt.
///
/// ┌ form (scrolls) ──────────────┐
/// │ ...                          │
/// └──────────────────────────────┘
/// ─────────────────────────────────────────────────────────────
/// Unsaved changes                       [Discard] [Save changes]
/// ```
///
/// The bottom bar only appears when [onSave] is given (sections that edit
/// something). Its buttons are enabled while [hasChanges] is true.
class SettingsPage extends StatelessWidget {
  final String title;
  final String subtitle;

  /// The section's content. It scrolls, and grows no wider than
  /// AppSizes.settingsFormMaxWidth so text fields don't stretch across a
  /// big screen.
  final List<Widget> children;

  final bool hasChanges;
  final bool isSaving;
  final VoidCallback? onSave;
  final VoidCallback? onDiscard;

  const SettingsPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.hasChanges = false,
    this.isSaving = false,
    this.onSave,
    this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.s24,
            AppSpacing.s24,
            AppSpacing.s24,
            AppSpacing.s16,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.title),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      subtitle,
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s16),
              const OwnerModeBadge(),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s24,
              AppSpacing.s8,
              AppSpacing.s24,
              AppSpacing.s24,
            ),
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSizes.settingsFormMaxWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ),
        ),
        if (onSave != null) _buildSaveBar(),
      ],
    );
  }

  Widget _buildSaveBar() {
    final canSave = hasChanges && !isSaving;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s24,
        vertical: AppSpacing.s16,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border, width: AppSizes.borderWidth),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              hasChanges ? 'Unsaved changes' : 'All changes saved',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body.copyWith(
                color: hasChanges ? AppColors.accentInk : AppColors.muted,
              ),
            ),
          ),
          AppButton(
            label: 'Discard',
            variant: AppButtonVariant.secondary,
            onPressed: canSave ? onDiscard : null,
          ),
          const SizedBox(width: AppSpacing.s12),
          AppButton(
            label: isSaving ? 'Saving…' : 'Save changes',
            onPressed: canSave ? onSave : null,
          ),
        ],
      ),
    );
  }
}

/// A heading inside a settings form, with an optional line under it.
class SettingsGroupTitle extends StatelessWidget {
  final String title;
  final String? description;

  const SettingsGroupTitle({super.key, required this.title, this.description});

  @override
  Widget build(BuildContext context) {
    final description = this.description;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.heading),
          if (description != null) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(
              description,
              style: AppTextStyles.body.copyWith(color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// A row with a label (and optional caption) on the left and an on/off
/// switch on the right. Tapping anywhere on the row flips the switch.
class SettingsSwitchRow extends StatelessWidget {
  final String label;
  final String? caption;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SettingsSwitchRow({
    super.key,
    required this.label,
    this.caption,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final caption = this.caption;
    return InkWell(
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.buttonLarge),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: AppTextStyles.item),
                  if (caption != null)
                    Text(caption, style: AppTextStyles.caption),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.s16),
            AppSwitch(value: value, onChanged: onChanged, semanticLabel: label),
          ],
        ),
      ),
    );
  }
}

/// A card with a round icon, a title and a message, for sections that
/// aren't built yet ("Printer setup comes in phase 7").
class SettingsInfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const SettingsInfoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.all(AppSpacing.s24),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.s16),
            decoration: const BoxDecoration(
              color: AppColors.tile,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: AppSizes.iconLarge, color: AppColors.muted),
          ),
          const SizedBox(width: AppSpacing.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.item),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  message,
                  style: AppTextStyles.body.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
