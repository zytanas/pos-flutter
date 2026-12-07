import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/screens/settings/backup_section.dart';
import 'package:pos_flutter/screens/settings/discounts_section.dart';
import 'package:pos_flutter/screens/settings/receipt_section.dart';
import 'package:pos_flutter/screens/settings/staff_section.dart';
import 'package:pos_flutter/screens/settings/store_info_section.dart';
import 'package:pos_flutter/services/backup_service.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/settings_service.dart';
import 'package:pos_flutter/services/staff_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/widgets/confirm_dialog.dart';
import 'package:pos_flutter/widgets/settings_nav.dart';
import 'package:pos_flutter/widgets/settings_page.dart';

/// The sections of Settings, in the order they appear on the left.
enum SettingsSection {
  storeInfo('Store info', Icons.storefront_outlined),
  receipt('Receipt', Icons.receipt_long_outlined),
  discounts('Discounts & VAT', Icons.percent),
  staff('Staff & PINs', Icons.badge_outlined),
  backup('Backup & restore', Icons.backup_outlined),
  printer('Printer', Icons.print_outlined),
  activityLog('Activity log', Icons.manage_search),
  about('About', Icons.info_outline);

  const SettingsSection(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Settings (owner only; the app shell asks for the owner PIN first).
///
/// ```
/// | Settings           | Store info                 [🔒 Owner mode] |
/// | [🏪 Store info   ] | Printed at the top of every receipt.        |
/// |  🧾 Receipt        | ┌ Store name ─────────────┐                 |
/// |  %  Discounts & VAT| │ ...                     │                 |
/// |  ...               | └─────────────────────────┘                 |
/// |                    | Unsaved changes      [Discard] [Save changes]|
/// ```
///
/// Left: the list of sections. Right: the chosen section. Sections that
/// edit something keep their changes until "Save changes"; switching to
/// another section with unsaved changes asks first.
class SettingsScreen extends StatefulWidget {
  final SettingsService settingsService;
  final StaffService staffService;
  final BackupService backupService;
  final DatabaseService databaseService;

  /// After a backup is restored (see BackupSection.onRestored).
  final ValueChanged<String> onRestored;

  const SettingsScreen({
    super.key,
    required this.settingsService,
    required this.staffService,
    required this.backupService,
    required this.databaseService,
    required this.onRestored,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  SettingsSection _selected = SettingsSection.storeInfo;

  /// True while the open section has changes that aren't saved yet.
  bool _hasUnsavedChanges = false;

  Future<void> _select(SettingsSection section) async {
    if (section == _selected) return;
    if (_hasUnsavedChanges) {
      final discard = await showConfirmDialog(
        context: context,
        title: 'Discard changes?',
        message:
            'Your changes to ${_selected.label} are not saved yet. '
            'If you leave, they will be lost.',
        confirmLabel: 'Discard',
        cancelLabel: 'Keep editing',
      );
      if (!discard || !mounted) return;
    }
    setState(() {
      _selected = section;
      _hasUnsavedChanges = false;
    });
  }

  void _onUnsavedChanged(bool hasChanges) {
    if (hasChanges != _hasUnsavedChanges) {
      setState(() => _hasUnsavedChanges = hasChanges);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsNav<SettingsSection>(
            entries: [
              for (final section in SettingsSection.values)
                SettingsNavEntry(
                  value: section,
                  label: section.label,
                  icon: section.icon,
                ),
            ],
            selected: _selected,
            onSelected: _select,
          ),
          Expanded(
            child: ColoredBox(
              color: AppColors.surface,
              child: _buildSection(_selected),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(SettingsSection section) {
    return switch (section) {
      SettingsSection.storeInfo => StoreInfoSection(
        settingsService: widget.settingsService,
        onUnsavedChanged: _onUnsavedChanged,
      ),
      SettingsSection.receipt => ReceiptSection(
        settingsService: widget.settingsService,
        onUnsavedChanged: _onUnsavedChanged,
      ),
      SettingsSection.discounts => DiscountsSection(
        settingsService: widget.settingsService,
        onUnsavedChanged: _onUnsavedChanged,
      ),
      SettingsSection.printer => const SettingsPage(
        title: 'Printer',
        subtitle: 'Bluetooth and USB receipt printers.',
        children: [
          SettingsInfoCard(
            icon: Icons.print_outlined,
            title: 'Printer setup comes in phase 7',
            message:
                'You will be able to find, pair and test a 58mm or 80mm '
                'receipt printer here.',
          ),
        ],
      ),
      SettingsSection.staff => StaffSection(staffService: widget.staffService),
      SettingsSection.backup => BackupSection(
        backupService: widget.backupService,
        staffService: widget.staffService,
        databaseService: widget.databaseService,
        onRestored: widget.onRestored,
      ),
      // Built in the next step of phase 9.
      SettingsSection.activityLog || SettingsSection.about => SettingsPage(
        title: section.label,
        subtitle: 'Coming in the next step of phase 9.',
        children: [
          SettingsInfoCard(
            icon: section.icon,
            title: section.label,
            message: 'This section is not built yet.',
          ),
        ],
      ),
    };
  }
}
