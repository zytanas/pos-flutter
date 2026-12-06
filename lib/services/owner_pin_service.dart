import 'package:flutter/foundation.dart';

import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/utils/pin_hash.dart';

/// The result of checking a PIN.
enum PinCheckResult {
  correct,
  wrong,

  /// Too many wrong tries: the PIN wasn't even checked. See
  /// [OwnerPinService.lockoutRemaining].
  lockedOut,
}

/// The owner PIN: set it once, then check it to unlock owner-only sections
/// (menu management, reports, settings).
///
/// Only a hash of the PIN is stored (see utils/pin_hash.dart). After
/// [maxAttempts] wrong tries in a row, checking is refused for
/// [lockoutDuration], so nobody can try all PINs quickly at the counter.
///
/// Phase 9 adds changing the PIN and cashier PINs.
class OwnerPinService {
  OwnerPinService(this._database, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const String _settingKey = 'owner_pin_hash';
  static const int maxAttempts = 5;
  static const Duration lockoutDuration = Duration(seconds: 30);

  final DatabaseService _database;

  /// Where "now" comes from. Tests pass a fake clock so they can jump ahead
  /// 30 seconds without waiting.
  final DateTime Function() _clock;

  int _wrongAttempts = 0;
  DateTime? _lockedUntil;

  /// Whether an owner PIN has been chosen yet.
  Future<bool> hasPin() async =>
      await _database.getSetting(_settingKey) != null;

  /// Saves [pin] (4–6 digits) as the owner PIN. Only for the first time:
  /// it refuses to replace an existing PIN, so nobody can take over owner
  /// mode by "setting it up again". Changing it comes in phase 9.
  Future<void> setFirstPin(String pin) async {
    if (!isValidPin(pin)) {
      throw ArgumentError('The PIN must be 4 to 6 digits.');
    }
    if (await hasPin()) {
      throw StateError('An owner PIN is already set.');
    }
    // Flutter note: `compute` runs the slow hashing in the background (on
    // another isolate, a separate worker like a JS Web Worker), so the
    // screen doesn't freeze for the third of a second it takes.
    final hash = await compute(createPinHash, pin);
    await _database.setSetting(_settingKey, hash);
  }

  /// How long until PINs can be tried again, or null if they can now.
  Duration? get lockoutRemaining {
    final until = _lockedUntil;
    if (until == null) return null;
    final remaining = until.difference(_clock());
    return remaining > Duration.zero ? remaining : null;
  }

  /// Checks [pin] against the saved owner PIN.
  Future<PinCheckResult> check(String pin) async {
    if (lockoutRemaining != null) return PinCheckResult.lockedOut;

    final stored = await _database.getSetting(_settingKey);
    // Dart note: `(pin, stored)` is a record, so `compute` can pass both
    // values to the background worker as one argument.
    final ok =
        stored != null && await compute(_verifyInBackground, (pin, stored));

    if (ok) {
      _wrongAttempts = 0;
      _lockedUntil = null;
      return PinCheckResult.correct;
    }

    _wrongAttempts++;
    if (_wrongAttempts >= maxAttempts) {
      _wrongAttempts = 0;
      _lockedUntil = _clock().add(lockoutDuration);
    }
    return PinCheckResult.wrong;
  }
}

/// Top level (not inside the class), because `compute` can only run plain
/// functions in the background.
bool _verifyInBackground((String, String) input) {
  final (pin, stored) = input;
  return verifyPinHash(pin, stored);
}
