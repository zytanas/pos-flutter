import 'package:flutter/foundation.dart';

import 'package:pos_flutter/models/app_settings.dart';
import 'package:pos_flutter/services/audit_details.dart';
import 'package:pos_flutter/services/database_service.dart';

/// Holds the owner's settings (store info, receipt, ...) for the whole app.
///
/// The app makes one SettingsService at start-up, loads it, and hands it to
/// the screens that need it (like the DatabaseService). Screens read
/// [current] when they need a value, e.g. when building a receipt; the
/// Settings screen calls [save].
class SettingsService {
  final DatabaseService _db;

  SettingsService(this._db);

  /// The saved settings. Defaults until [load] has run.
  ///
  /// Flutter note: a ValueNotifier tells its listeners when the value
  /// changes (like a Vue `ref` you can `watch`), so a screen that shows a
  /// setting can redraw after the owner saves a new one.
  final ValueNotifier<AppSettings> settings = ValueNotifier(
    AppSettings.defaults,
  );

  AppSettings get current => settings.value;

  /// Reads the settings from the database. If that fails, the defaults stay
  /// in place so the app still works (receipts just show the placeholders).
  Future<void> load() async {
    try {
      settings.value = AppSettings.fromMap(await _db.getAllSettings());
    } catch (error, stackTrace) {
      debugPrint('Could not load settings: $error\n$stackTrace');
    }
  }

  /// Saves [updated] and logs what changed in the activity log. Returns
  /// false (and saves nothing) when nothing changed.
  Future<bool> save(AppSettings updated) async {
    final details = describeSettingsChanges(current, updated);
    if (details == null) return false;
    await _db.saveSettings(updated.toMap(), auditDetails: details);
    settings.value = updated;
    return true;
  }
}
