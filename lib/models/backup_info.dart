/// What a backup file holds, read before restoring it, so the owner can
/// check it's the right one: when it was made and how many orders it has.
class BackupInfo {
  /// The database version the file was made with (1 = phase 2). Older
  /// backups are upgraded when restored.
  final int databaseVersion;

  /// When "Back up now" made it, or null for a copy of the database made
  /// some other way.
  final DateTime? createdAt;

  /// All sales in it, voided and refunded ones included.
  final int orderCount;

  /// The newest sale in it, or null if it has none.
  final DateTime? lastOrderAt;

  const BackupInfo({
    required this.databaseVersion,
    required this.createdAt,
    required this.orderCount,
    required this.lastOrderAt,
  });
}

/// Something went wrong with a backup file. [message] is written for the
/// owner and shown as is.
///
/// Dart note: `implements Exception` marks it as an error meant to be
/// caught and handled (like a custom `class BackupError extends Error` in
/// JS), not a bug.
class BackupException implements Exception {
  final String message;

  const BackupException(this.message);

  @override
  String toString() => 'BackupException: $message';
}

/// The `app_settings` key written into each backup file (not into the
/// app's own data): when it was made, in milliseconds since 1970.
const String backupCreatedAtKey = 'backup_created_at';
