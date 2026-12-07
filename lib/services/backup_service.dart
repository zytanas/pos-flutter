import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import 'package:pos_flutter/models/audit_entry.dart';
import 'package:pos_flutter/models/backup_info.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/utils/date_time_format.dart';

/// Hands a finished backup file to the owner (the Android share sheet).
/// Returns false if they closed the sheet without choosing anything.
typedef ShareBackupFile = Future<bool> Function(String path);

/// Lets the owner choose a backup file. Returns its contents, or null if
/// they cancelled. (On Android the picked file isn't a normal path, so it
/// is read as a stream of bytes.)
typedef PickBackupFile = Future<Stream<List<int>>?> Function();

/// Backing up all the app's data to a file, and restoring it.
///
/// - "Back up now" copies the database to
///   `pos-backup-YYYY-MM-DD-HHmm.db` and opens the share sheet, so the
///   owner can save it to Google Drive, email it, and so on.
/// - Restore checks the chosen file, saves the current data to a backup
///   first (`pos-before-restore-...db`), then replaces the data.
/// - It remembers when the last backup was shared ([lastBackupAt]), for
///   Settings and the 7-day reminder on the Order screen.
///
/// The latest [keepFiles] backup files also stay in the app's own folder
/// (they go away if the app is uninstalled, which is why sharing them
/// somewhere else matters).
///
/// The share sheet and file picker come from the share_plus and
/// file_picker packages. Tests pass their own [share] and [pick].
class BackupService {
  BackupService(
    this._db, {
    ShareBackupFile? share,
    PickBackupFile? pick,
    this.keepFiles = 10,
  }) : _share = share ?? _shareWithSheet,
       _pick = pick ?? _pickWithPicker;

  /// The Order screen reminds after this long without a backup.
  static const Duration reminderAfter = Duration(days: 7);

  /// The `app_settings` key for [lastBackupAt] (milliseconds since 1970).
  static const String lastBackupKey = 'last_backup_at';

  final DatabaseService _db;
  final ShareBackupFile _share;
  final PickBackupFile _pick;
  final int keepFiles;

  /// When a backup was last made and shared, or null if never.
  final ValueNotifier<DateTime?> lastBackupAt = ValueNotifier(null);

  DateTime? _firstSaleAt;

  /// Reads [lastBackupAt] (call once at startup, and after a restore).
  Future<void> load() async {
    try {
      final saved = await _db.getSetting(lastBackupKey);
      final millis = saved == null ? null : int.tryParse(saved);
      lastBackupAt.value = millis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(millis);
      _firstSaleAt = await _db.firstSaleAt();
    } catch (error, stackTrace) {
      // Not worth stopping the app for: it only means no reminder.
      debugPrint('Backup status: $error\n$stackTrace');
    }
  }

  /// Whether the Order screen should remind to back up: the last backup is
  /// 7 or more days old, or there has never been one and the first sale
  /// was 7 or more days ago (a new tablet isn't nagged on day one).
  bool reminderDue(DateTime now) {
    final since = lastBackupAt.value ?? _firstSaleAt;
    return since != null && now.difference(since) >= reminderAfter;
  }

  /// Whole days since [lastBackupAt], or null if there was none.
  int? daysSinceLastBackup(DateTime now) {
    final last = lastBackupAt.value;
    return last == null ? null : now.difference(last).inDays;
  }

  // ---------- Backing up ----------

  /// Makes a backup file and opens the share sheet. Returns false if the
  /// owner closed the sheet without saving it anywhere (then it doesn't
  /// count as a backup).
  Future<bool> backUpAndShare() async {
    final now = _db.now();
    final path = await _writeBackup('pos-backup', now);
    final shared = await _share(path);
    if (!shared) return false;

    await _db.setSetting(lastBackupKey, '${now.millisecondsSinceEpoch}');
    await _db.addAuditEntry(
      AuditAction.backupMade,
      actor: AuditActor.owner,
      details: p.basename(path),
    );
    lastBackupAt.value = now;
    return true;
  }

  /// "pos-backup-2026-12-07-1530.db".
  static String fileName(String prefix, DateTime at) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '$prefix-${at.year}-${two(at.month)}-${two(at.day)}-'
        '${two(at.hour)}${two(at.minute)}.db';
  }

  /// The app's own folder for backup files, next to the database.
  Future<Directory> backupsFolder() async {
    final folder = Directory(
      p.join(p.dirname(await _db.filePath()), 'backups'),
    );
    await folder.create(recursive: true);
    return folder;
  }

  Future<String> _writeBackup(String prefix, DateTime at) async {
    final folder = await backupsFolder();
    final path = p.join(folder.path, fileName(prefix, at));
    await _db.copyDatabaseTo(path, at);
    await _deleteOldBackups(folder);
    return path;
  }

  /// Keeps the newest [keepFiles] backups in the app's folder.
  Future<void> _deleteOldBackups(Directory folder) async {
    final files = [
      for (final entity in await folder.list().toList())
        if (entity is File &&
            entity.path.endsWith('.db') &&
            p.basename(entity.path) != _candidateName)
          entity,
    ];
    if (files.length <= keepFiles) return;
    // Newest first; files from the same moment by name (the name has the
    // time in it).
    files.sort((a, b) {
      final byTime = b.lastModifiedSync().compareTo(a.lastModifiedSync());
      return byTime != 0 ? byTime : b.path.compareTo(a.path);
    });
    for (final old in files.skip(keepFiles)) {
      await old.delete();
    }
  }

  // ---------- Restoring ----------

  static const String _candidateName = 'restore-candidate.db';

  /// Lets the owner choose a backup file and copies it into the app's
  /// folder. Returns its path there, or null if they cancelled.
  Future<String?> pickBackup() async {
    final bytes = await _pick();
    if (bytes == null) return null;
    final folder = await backupsFolder();
    final candidate = File(p.join(folder.path, _candidateName));
    final sink = candidate.openWrite();
    try {
      await sink.addStream(bytes);
    } finally {
      await sink.close();
    }
    return candidate.path;
  }

  /// What's in the backup at [path]. Throws a [BackupException] if it isn't
  /// one this app can restore.
  Future<BackupInfo> inspect(String path) => _db.inspectBackup(path);

  /// Replaces all data with the backup at [path] (checked with [inspect]).
  ///
  /// The current data is saved first as `pos-before-restore-...db`; if the
  /// restore fails, it's put back and a [BackupException] is thrown.
  /// Returns the name of that file, for the message to the owner.
  ///
  /// Afterwards nobody is signed in (the backup may have other staff), so
  /// the app must go back to the lock screen.
  Future<String> restore(String path, BackupInfo info) async {
    final now = _db.now();
    final lastBackup = lastBackupAt.value;
    // The person signed in may not exist in the backup's staff list.
    _db.signedInStaffId = null;

    final safetyCopy = await _writeBackup('pos-before-restore', now);
    try {
      await _db.replaceDatabaseWith(path);
    } catch (error, stackTrace) {
      debugPrint('Restore: $error\n$stackTrace');
      await _db.replaceDatabaseWith(safetyCopy);
      throw const BackupException(
        'Could not restore that backup. Your data was not changed.',
      );
    }

    // "Last backup" is about this tablet's backups, not the file's.
    if (lastBackup == null) {
      await _db.deleteSetting(lastBackupKey);
    } else {
      await _db.setSetting(
        lastBackupKey,
        '${lastBackup.millisecondsSinceEpoch}',
      );
    }
    await _db.deleteSetting(backupCreatedAtKey);

    final safetyName = p.basename(safetyCopy);
    await _db.addAuditEntry(
      AuditAction.backupRestored,
      actor: AuditActor.owner,
      details:
          '${describeBackup(info)}. Data before the restore was saved as '
          '$safetyName',
    );
    try {
      await File(path).delete();
    } catch (_) {
      // Only a leftover copy; it's replaced next time.
    }
    await load();
    return safetyName;
  }

  /// "Backup of Dec 6, 2026 · 3:05 PM, 245 orders".
  static String describeBackup(BackupInfo info) {
    final createdAt = info.createdAt;
    final when = createdAt == null
        ? 'Backup'
        : 'Backup of ${formatDate(createdAt)} · ${formatTime(createdAt)}';
    final orders = info.orderCount == 1
        ? '1 order'
        : '${info.orderCount} orders';
    return '$when, $orders';
  }
}

// ---------- The real share sheet and file picker ----------

Future<bool> _shareWithSheet(String path) async {
  final result = await SharePlus.instance.share(
    ShareParams(
      files: [XFile(path, mimeType: 'application/octet-stream')],
      subject: 'POS backup ${p.basename(path)}',
    ),
  );
  // Android often can't tell what was chosen ("unavailable"); only a
  // closed sheet counts as not saved.
  return result.status != ShareResultStatus.dismissed;
}

Future<Stream<List<int>>?> _pickWithPicker() async {
  final file = await FilePicker.pickFile(dialogTitle: 'Choose a backup file');
  return file?.readAsByteStream();
}
