import 'package:flutter/foundation.dart';

import 'package:pos_flutter/models/audit_entry.dart';
import 'package:pos_flutter/models/staff_member.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/utils/pin_hash.dart';
import 'package:pos_flutter/utils/recovery_code.dart';

/// The result of checking a PIN.
enum PinCheckResult {
  correct,
  wrong,

  /// Too many wrong tries: the PIN wasn't even checked. See
  /// [StaffService.lockoutRemaining].
  lockedOut,
}

/// Staff profiles, signing in and out, and every PIN in the app.
///
/// - One owner and any number of cashiers, each with a 4–6 digit PIN.
///   Only hashes are stored (see utils/pin_hash.dart).
/// - [signedIn] is whoever signed in at the lock screen. The database
///   stamps their id on every new sale, void, refund and log entry.
/// - The owner PIN also unlocks owner mode and approves voids and refunds
///   ([checkOwnerPin]).
/// - The owner has a recovery code (utils/recovery_code.dart) to set a new
///   PIN if they forget theirs. It's shown once, whenever the owner PIN is
///   set or reset.
/// - After [maxAttempts] wrong tries in a row (any PIN or recovery code,
///   anywhere in the app), checking is refused for [lockoutDuration], so
///   nobody can try all PINs quickly at the counter.
///
/// The app makes one StaffService (in the app shell's parent) and passes
/// it to the screens that need it.
class StaffService {
  StaffService(
    this._database, {
    DateTime Function()? clock,
    String Function()? newRecoveryCode,
  }) : _clock = clock ?? DateTime.now,
       _newRecoveryCode = newRecoveryCode ?? generateRecoveryCode;

  static const int maxAttempts = 5;
  static const Duration lockoutDuration = Duration(seconds: 30);

  final DatabaseService _database;

  /// Where "now" comes from. Tests pass a fake clock so they can jump ahead
  /// 30 seconds without waiting.
  final DateTime Function() _clock;

  /// Makes recovery codes. Tests pass one that returns a known code.
  final String Function() _newRecoveryCode;

  int _wrongAttempts = 0;
  DateTime? _lockedUntil;

  /// Who is signed in, or null while the lock screen shows.
  ///
  /// Flutter note: a ValueNotifier tells its listeners when it changes (like
  /// a Vue `ref` you `watch`); the app shell listens to show or hide the
  /// lock screen.
  final ValueNotifier<StaffMember?> signedIn = ValueNotifier(null);

  StaffMember? get current => signedIn.value;

  // ---------- Reading ----------

  /// Everyone, the owner first. Includes inactive cashiers.
  Future<List<StaffMember>> allStaff() => _database.getStaff();

  /// The people who can sign in (the lock screen list).
  Future<List<StaffMember>> activeStaff() async => [
    for (final member in await allStaff())
      if (member.isActive) member,
  ];

  Future<StaffMember?> owner() async {
    for (final member in await allStaff()) {
      if (member.isOwner) return member;
    }
    return null;
  }

  /// Whether the owner profile (and so an owner PIN) exists yet.
  Future<bool> hasOwner() async => await owner() != null;

  Future<bool> hasRecoveryCode() async =>
      await _database.getRecoveryHash() != null;

  // ---------- First run ----------

  /// Creates the owner profile with [pin] and returns the recovery code to
  /// show (once). Only when there's no owner yet: it refuses to replace
  /// one, so nobody can take over by "setting up again".
  ///
  /// It doesn't sign the owner in: the lock screen shows the code first,
  /// then signs in with the new PIN ([signIn]).
  Future<String> setUpOwner({required String name, required String pin}) async {
    final cleanName = await _checkNewName(name);
    _checkPin(pin);
    if (await hasOwner()) {
      throw StateError('The owner is already set up.');
    }
    final code = _newRecoveryCode();
    await _database.insertStaff(
      name: cleanName,
      role: StaffRole.owner,
      pinHash: await _hash(pin),
      recoveryHash: await _hash(normalizeRecoveryCode(code)),
      action: AuditAction.ownerPinSet,
    );
    return code;
  }

  // ---------- Signing in and out ----------

  /// How long until PINs can be tried again, or null if they can now.
  Duration? get lockoutRemaining {
    final until = _lockedUntil;
    if (until == null) return null;
    final remaining = until.difference(_clock());
    return remaining > Duration.zero ? remaining : null;
  }

  /// Signs [member] in if [pin] is theirs.
  Future<PinCheckResult> signIn(StaffMember member, String pin) async {
    final result = await _checkPinOf(
      member,
      pin,
      failedDetails: 'Sign in as ${member.name}',
    );
    if (result == PinCheckResult.correct) await _signInAs(member);
    return result;
  }

  /// Lock: logs it (as the person leaving) and signs out.
  Future<void> lock() async {
    final leaving = current;
    if (leaving == null) return;
    await _database.addAuditEntry(
      AuditAction.locked,
      actor: leaving.isOwner ? AuditActor.owner : AuditActor.cashier,
      details: leaving.name,
    );
    _database.signedInStaffId = null;
    signedIn.value = null;
  }

  /// Signs out without a log entry. Only after restoring a backup: the
  /// restored data may not have this person, so there's nothing to log
  /// them against.
  void forgetSignIn() {
    _database.signedInStaffId = null;
    signedIn.value = null;
  }

  Future<void> _signInAs(StaffMember member) async {
    // Stamped first, so the "Signed in" entry carries their name; the
    // screen changes only once it's saved.
    _database.signedInStaffId = member.id;
    await _database.addAuditEntry(
      AuditAction.signedIn,
      actor: member.isOwner ? AuditActor.owner : AuditActor.cashier,
      details: member.name,
    );
    signedIn.value = member;
  }

  // ---------- The owner PIN ----------

  /// Checks [pin] against the owner PIN (owner mode, approvals).
  ///
  /// [approving] says what the PIN is for when it approves one action
  /// instead of unlocking owner mode, e.g. "Void order #0024". Then a
  /// correct PIN is not logged as "Owner mode unlocked" (the approved
  /// action logs itself), and wrong PINs say what they were trying to
  /// approve.
  Future<PinCheckResult> checkOwnerPin(String pin, {String? approving}) async {
    final ownerMember = await owner();
    if (ownerMember == null) return PinCheckResult.wrong;
    final result = await _checkPinOf(
      ownerMember,
      pin,
      failedDetails: approving,
    );
    if (result == PinCheckResult.correct && approving == null) {
      await _database.addAuditEntry(
        AuditAction.ownerUnlocked,
        actor: AuditActor.owner,
      );
    }
    return result;
  }

  // ---------- Managing staff (Settings → Staff & PINs, owner mode) ----------

  /// Why [name] can't be used, or null if it can. Names must be unique
  /// (ignoring capitals), so the lock screen never shows two "Ana"s.
  /// [except] is the person being renamed (keeping their name is fine).
  Future<String?> nameError(String name, {StaffMember? except}) async {
    final clean = name.trim();
    if (clean.isEmpty) return 'Enter a name.';
    if (clean.length > StaffMember.maxNameLength) {
      return 'Use at most ${StaffMember.maxNameLength} characters.';
    }
    for (final member in await allStaff()) {
      if (member.id != except?.id &&
          member.name.toLowerCase() == clean.toLowerCase()) {
        return '${member.name} already has a profile.';
      }
    }
    return null;
  }

  Future<StaffMember> addCashier({
    required String name,
    required String pin,
  }) async {
    final cleanName = await _checkNewName(name);
    _checkPin(pin);
    return _database.insertStaff(
      name: cleanName,
      role: StaffRole.cashier,
      pinHash: await _hash(pin),
      action: AuditAction.staffAdded,
    );
  }

  Future<void> rename(StaffMember member, String name) async {
    final cleanName = await _checkNewName(name, except: member);
    if (cleanName == member.name) return;
    await _database.renameStaff(member, cleanName);
    if (current?.id == member.id) {
      signedIn.value = member.copyWith(name: cleanName);
    }
  }

  /// Turns a cashier's profile on or off. The owner can't be turned off.
  Future<void> setActive(StaffMember member, bool isActive) async {
    if (member.isOwner) {
      throw ArgumentError('The owner profile is always active.');
    }
    if (member.isActive == isActive) return;
    await _database.setStaffActive(member, isActive);
  }

  /// Gives a cashier a new PIN (they forgot theirs, or it was seen).
  Future<void> resetCashierPin(StaffMember member, String pin) async {
    if (member.isOwner) {
      throw ArgumentError('Use changeOwnerPin for the owner.');
    }
    _checkPin(pin);
    await _database.setStaffPin(
      member,
      pinHash: await _hash(pin),
      action: AuditAction.staffPinReset,
    );
  }

  /// Sets a new owner PIN, and a new recovery code (returned, to show
  /// once): the old code stops working.
  Future<String> changeOwnerPin(String pin) async {
    _checkPin(pin);
    final ownerMember = await _requireOwner();
    final code = _newRecoveryCode();
    await _database.setStaffPin(
      ownerMember,
      pinHash: await _hash(pin),
      recoveryHash: await _hash(normalizeRecoveryCode(code)),
      action: AuditAction.ownerPinChanged,
    );
    return code;
  }

  /// Makes a new recovery code (for owners set up before recovery codes
  /// existed, or a lost code), and returns it to show once.
  Future<String> createRecoveryCode() async {
    await _requireOwner();
    final code = _newRecoveryCode();
    await _database.setRecoveryHash(await _hash(normalizeRecoveryCode(code)));
    return code;
  }

  // ---------- Forgotten owner PIN ----------

  /// Whether [code] is the owner's recovery code. Wrong codes count toward
  /// the lockout and are logged, like wrong PINs.
  Future<PinCheckResult> checkRecoveryCode(String code) async {
    if (lockoutRemaining != null) return PinCheckResult.lockedOut;
    final stored = await _database.getRecoveryHash();
    final ok =
        stored != null &&
        isValidRecoveryCode(code) &&
        await compute(_verifyInBackground, (
          normalizeRecoveryCode(code),
          stored,
        ));
    if (ok) {
      _resetAttempts();
      return PinCheckResult.correct;
    }
    await _recordWrongAttempt('Recovery code');
    return PinCheckResult.wrong;
  }

  /// Sets a new owner PIN with the recovery [code] and returns a new
  /// recovery code to show (the used one stops working). Returns null,
  /// changing nothing, if the code is wrong or PINs are locked out.
  ///
  /// Like [setUpOwner], it doesn't sign in: the lock screen shows the new
  /// code first, then signs in with the new PIN.
  Future<String?> recoverOwnerPin({
    required String code,
    required String newPin,
  }) async {
    _checkPin(newPin);
    if (await checkRecoveryCode(code) != PinCheckResult.correct) return null;
    final ownerMember = await _requireOwner();
    final newCode = _newRecoveryCode();
    // Nobody is signed in at the lock screen. Stamp this entry with the
    // owner (only the owner has the code), then go back to nobody.
    final before = _database.signedInStaffId;
    _database.signedInStaffId = ownerMember.id;
    try {
      await _database.setStaffPin(
        ownerMember,
        pinHash: await _hash(newPin),
        recoveryHash: await _hash(normalizeRecoveryCode(newCode)),
        action: AuditAction.ownerPinRecovered,
      );
    } finally {
      _database.signedInStaffId = before;
    }
    return newCode;
  }

  // ---------- Helpers ----------

  Future<PinCheckResult> _checkPinOf(
    StaffMember member,
    String pin, {
    String? failedDetails,
  }) async {
    if (lockoutRemaining != null) return PinCheckResult.lockedOut;
    final stored = await _database.getStaffPinHash(member.id);
    // Dart note: `(pin, stored)` is a record, so `compute` can pass both
    // values to the background worker as one argument.
    final ok =
        stored != null &&
        member.isActive &&
        await compute(_verifyInBackground, (pin, stored));
    if (ok) {
      _resetAttempts();
      return PinCheckResult.correct;
    }
    await _recordWrongAttempt(failedDetails);
    return PinCheckResult.wrong;
  }

  void _resetAttempts() {
    _wrongAttempts = 0;
    _lockedUntil = null;
  }

  /// Counts a wrong PIN or code, starts the lockout after [maxAttempts],
  /// and logs it. [what] says what was being tried ("Sign in as Ana",
  /// "Void order #0024").
  Future<void> _recordWrongAttempt(String? what) async {
    _wrongAttempts++;
    var details = 'Attempt $_wrongAttempts of $maxAttempts';
    if (what != null) details = '$what: $details';
    if (_wrongAttempts >= maxAttempts) {
      _wrongAttempts = 0;
      _lockedUntil = _clock().add(lockoutDuration);
      details += ', locked for ${lockoutDuration.inSeconds} seconds';
    }
    // Logged as cashier: whoever typed it hasn't proved they're the owner.
    await _database.addAuditEntry(
      AuditAction.pinFailed,
      actor: AuditActor.cashier,
      details: details,
    );
  }

  Future<StaffMember> _requireOwner() async {
    final ownerMember = await owner();
    if (ownerMember == null) throw StateError('The owner is not set up.');
    return ownerMember;
  }

  /// The trimmed name, or throws ArgumentError with the reason it can't be
  /// used (the screens check [nameError] first and show it).
  Future<String> _checkNewName(String name, {StaffMember? except}) async {
    final error = await nameError(name, except: except);
    if (error != null) throw ArgumentError(error);
    return name.trim();
  }

  void _checkPin(String pin) {
    if (!isValidPin(pin)) {
      throw ArgumentError('The PIN must be 4 to 6 digits.');
    }
  }

  /// Flutter note: `compute` runs the slow hashing in the background (on
  /// another isolate, a separate worker like a JS Web Worker), so the
  /// screen doesn't freeze for the third of a second it takes.
  Future<String> _hash(String secret) => compute(createPinHash, secret);
}

/// Top level (not inside the class), because `compute` can only run plain
/// functions in the background.
bool _verifyInBackground((String, String) input) {
  final (secret, stored) = input;
  return verifyPinHash(secret, stored);
}
