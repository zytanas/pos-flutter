import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/models/backup_info.dart';
import 'package:pos_flutter/services/backup_service.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/staff_service.dart';
import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';
import 'package:pos_flutter/utils/date_time_format.dart';
import 'package:pos_flutter/widgets/app_button.dart';
import 'package:pos_flutter/widgets/confirm_dialog.dart';
import 'package:pos_flutter/widgets/owner_approval_dialog.dart';
import 'package:pos_flutter/widgets/section_card.dart';
import 'package:pos_flutter/widgets/settings_page.dart';

/// Settings → Backup & restore.
///
/// ```
/// ┌ Back up ──────────────────────────────────────────┐
/// │ Last backup: Dec 6, 2026 · 3:05 PM (1 day ago)    │
/// │ Saves all orders, the menu, staff and settings... │
/// │ [Back up now]                                     │
/// └───────────────────────────────────────────────────┘
/// ┌ Restore ──────────────────────────────────────────┐
/// │ Replaces everything on this tablet with a backup. │
/// │ [Choose backup file]                              │
/// └───────────────────────────────────────────────────┘
/// ```
///
/// Restoring: choose a file → the app checks it and shows its date and
/// order count → confirm → owner PIN → the current data is backed up on
/// the tablet → the backup replaces it → [onRestored] (the app goes back
/// to the lock screen with the restored data).
class BackupSection extends StatefulWidget {
  final BackupService backupService;
  final StaffService staffService;
  final DatabaseService databaseService;

  /// Called after a restore with the name of the file the previous data
  /// was saved to. The app shell reloads everything.
  final ValueChanged<String> onRestored;

  const BackupSection({
    super.key,
    required this.backupService,
    required this.staffService,
    required this.databaseService,
    required this.onRestored,
  });

  @override
  State<BackupSection> createState() => _BackupSectionState();
}

/// What the section is busy with; its button shows it.
enum _Busy {
  idle(''),
  backingUp('Making backup…'),
  checking('Checking file…'),
  restoring('Restoring…');

  const _Busy(this.label);

  final String label;
}

class _BackupSectionState extends State<BackupSection> {
  _Busy _busy = _Busy.idle;

  BackupService get _backups => widget.backupService;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _backUp() async {
    setState(() => _busy = _Busy.backingUp);
    try {
      final saved = await _backups.backUpAndShare();
      if (!mounted) return;
      _showMessage(
        saved
            ? 'Backup saved.'
            : 'Backup not saved. Choose where to keep it, like Google '
                  'Drive or Files.',
      );
    } catch (error, stackTrace) {
      debugPrint('Backup: $error\n$stackTrace');
      if (mounted) _showMessage('Could not make the backup. Try again.');
    } finally {
      if (mounted) setState(() => _busy = _Busy.idle);
    }
  }

  Future<void> _restore() async {
    setState(() => _busy = _Busy.checking);
    try {
      final path = await _backups.pickBackup();
      if (path == null || !mounted) return;
      final info = await _backups.inspect(path);
      if (!mounted) return;

      final confirmed = await showConfirmDialog(
        context: context,
        title: 'Restore this backup?',
        message:
            '${_describe(info)}\n\n'
            'Everything on this tablet (orders, menu, staff and settings) '
            'will be replaced by this backup. The current data is saved on '
            'this tablet first, just in case.',
        confirmLabel: 'Restore',
      );
      if (!confirmed || !mounted) return;

      final approved = await showOwnerApprovalDialog(
        context: context,
        staffService: widget.staffService,
        explanation: 'Approve restoring the backup.',
        approving: 'Restore backup',
        submitLabel: 'Restore',
      );
      if (!approved || !mounted) return;

      setState(() => _busy = _Busy.restoring);
      final safetyName = await _backups.restore(path, info);
      // The whole app reloads; this section goes away with it.
      widget.onRestored(safetyName);
    } on BackupException catch (error) {
      if (mounted) await _showProblem(error.message);
    } catch (error, stackTrace) {
      debugPrint('Restore: $error\n$stackTrace');
      if (mounted) {
        await _showProblem('Could not read that file. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = _Busy.idle);
    }
  }

  Future<void> _showProblem(String message) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Can't restore this file"),
        content: Text(message),
        actionsPadding: const EdgeInsets.all(AppSpacing.s24),
        actions: [
          AppButton(
            label: 'OK',
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ],
      ),
    );
  }

  /// "Backup of Dec 6, 2026 · 3:05 PM
  ///  245 orders, the last on Dec 6, 2026 · 2:58 PM"
  String _describe(BackupInfo info) {
    final createdAt = info.createdAt;
    final made = createdAt == null
        ? 'Backup file (date unknown)'
        : 'Backup of ${_dateTime(createdAt)}';
    final orders = info.orderCount == 1
        ? '1 order'
        : '${info.orderCount} orders';
    final lastOrderAt = info.lastOrderAt;
    final last = lastOrderAt == null
        ? ''
        : ', the last on ${_dateTime(lastOrderAt)}';
    return '$made\n$orders$last';
  }

  static String _dateTime(DateTime at) =>
      '${formatDate(at)} · ${formatTime(at)}';

  String _lastBackupText(DateTime? last) {
    if (last == null) return 'No backup yet';
    final days = _backups.daysSinceLastBackup(widget.databaseService.now())!;
    final ago = switch (days) {
      0 => 'today',
      1 => '1 day ago',
      _ => '$days days ago',
    };
    return 'Last backup: ${_dateTime(last)} ($ago)';
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: 'Backup & restore',
      subtitle: 'Keep a copy of your data somewhere safe, off this tablet.',
      children: [
        const SettingsGroupTitle(title: 'Back up'),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Flutter note: rebuilds just this text when a backup is made.
              ValueListenableBuilder<DateTime?>(
                valueListenable: _backups.lastBackupAt,
                builder: (context, last, _) {
                  final due = _backups.reminderDue(
                    widget.databaseService.now(),
                  );
                  return Text(
                    _lastBackupText(last),
                    style: AppTextStyles.item.copyWith(
                      color: due ? AppColors.accentInk : AppColors.ink,
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                'Saves all orders, the menu, staff and settings to one file, '
                'then lets you keep it in Google Drive, email or Files. Back '
                'up at least once a week. The file holds staff PINs in '
                'scrambled form; keep it private.',
                style: AppTextStyles.body.copyWith(color: AppColors.muted),
              ),
              const SizedBox(height: AppSpacing.s16),
              AppButton(
                label: _busy == _Busy.backingUp ? _busy.label : 'Back up now',
                icon: Icons.backup_outlined,
                size: AppButtonSize.large,
                onPressed: _busy == _Busy.idle ? _backUp : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s24),
        const SettingsGroupTitle(title: 'Restore'),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Replaces everything on this tablet with a backup file, for '
                'example on a new tablet or after a mistake. The current '
                'data is saved on this tablet first. Needs the owner PIN.',
                style: AppTextStyles.body.copyWith(color: AppColors.muted),
              ),
              const SizedBox(height: AppSpacing.s16),
              AppButton(
                label: _busy == _Busy.checking || _busy == _Busy.restoring
                    ? _busy.label
                    : 'Choose backup file',
                icon: Icons.restore,
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.large,
                onPressed: _busy == _Busy.idle ? _restore : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
