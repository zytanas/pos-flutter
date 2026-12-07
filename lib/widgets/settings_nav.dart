import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// One choice in [SettingsNav]: an icon and a label.
class SettingsNavEntry<T> {
  final T value;
  final String label;
  final IconData icon;

  const SettingsNavEntry({
    required this.value,
    required this.label,
    required this.icon,
  });
}

/// The left column of Settings: the title and the list of sections.
/// Same look as Menu management's category column.
///
/// ```
///  Settings
///  [🏪 Store info      ]   ← selected: ink
///   🧾 Receipt
///   %  Discounts & VAT
///   ...
/// ```
///
/// It only shows the choices; the Settings screen decides what happens
/// when one is tapped (e.g. ask to discard unsaved changes first).
class SettingsNav<T> extends StatelessWidget {
  final List<SettingsNavEntry<T>> entries;
  final T selected;
  final ValueChanged<T> onSelected;

  const SettingsNav({
    super.key,
    required this.entries,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSizes.settingsNavWidth,
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(
          right: BorderSide(
            color: AppColors.border,
            width: AppSizes.borderWidth,
          ),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.s12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s12,
              AppSpacing.s12,
              AppSpacing.s12,
              AppSpacing.s16,
            ),
            child: Text('Settings', style: AppTextStyles.title),
          ),
          for (final entry in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s4),
              child: SettingsNavTile(
                label: entry.label,
                icon: entry.icon,
                isSelected: entry.value == selected,
                onTap: () => onSelected(entry.value),
              ),
            ),
        ],
      ),
    );
  }
}

/// One row of [SettingsNav].
class SettingsNavTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const SettingsNavTile({
    super.key,
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.onInk : AppColors.ink;
    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? AppColors.ink : Colors.transparent,
        borderRadius: AppRadius.input,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: AppSizes.settingsNavRowHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: AppSizes.icon,
                    color: isSelected ? AppColors.accent : AppColors.muted,
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.item.copyWith(color: color),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
