import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pos_flutter/models/audit_entry.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/owner_pin_service.dart';

void main() {
  late Directory tempDir;
  late String dbPath;
  late DatabaseService db;

  /// A clock the test moves by hand.
  var now = DateTime(2026, 12, 6, 9);

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pos_pin_test');
    dbPath = '${tempDir.path}${Platform.pathSeparator}pos.db';
    db = DatabaseService(factory: databaseFactoryFfi, path: dbPath);
    now = DateTime(2026, 12, 6, 9);
  });

  tearDown(() async {
    await db.close();
    await tempDir.delete(recursive: true);
  });

  OwnerPinService service() => OwnerPinService(db, clock: () => now);

  test('no PIN at first; after setting one it checks, and survives a '
      'restart', () async {
    final pins = service();
    expect(await pins.hasPin(), isFalse);

    await pins.setFirstPin('2468');
    expect(await pins.hasPin(), isTrue);
    expect(await pins.check('2468'), PinCheckResult.correct);
    expect(await pins.check('1357'), PinCheckResult.wrong);

    // Only the hash is in the database, never the digits.
    final stored = await db.getSetting('owner_pin_hash');
    expect(stored, startsWith('pbkdf2-sha256\$'));
    expect(stored, isNot(contains('2468')));

    await db.close();
    db = DatabaseService(factory: databaseFactoryFfi, path: dbPath);
    expect(await service().check('2468'), PinCheckResult.correct);
  });

  test('the first PIN can only be set once, and must be 4–6 digits', () async {
    final pins = service();
    expect(() => pins.setFirstPin('12'), throwsArgumentError);
    expect(() => pins.setFirstPin('12ab'), throwsArgumentError);
    expect(await pins.hasPin(), isFalse);

    await pins.setFirstPin('2468');
    // "Setting it up again" can't replace the owner's PIN.
    await expectLater(pins.setFirstPin('1111'), throwsStateError);
    expect(await pins.check('2468'), PinCheckResult.correct);
  });

  test('5 wrong PINs lock it for 30 seconds, then it works again', () async {
    final pins = service();
    await pins.setFirstPin('2468');

    for (var i = 0; i < OwnerPinService.maxAttempts; i++) {
      expect(await pins.check('0000'), PinCheckResult.wrong);
    }
    expect(pins.lockoutRemaining, const Duration(seconds: 30));

    // Even the right PIN is refused while locked.
    now = now.add(const Duration(seconds: 29));
    expect(await pins.check('2468'), PinCheckResult.lockedOut);

    now = now.add(const Duration(seconds: 1));
    expect(pins.lockoutRemaining, isNull);
    expect(await pins.check('2468'), PinCheckResult.correct);
  });

  test('a correct PIN resets the count of wrong ones', () async {
    final pins = service();
    await pins.setFirstPin('2468');
    for (var i = 0; i < OwnerPinService.maxAttempts - 1; i++) {
      await pins.check('0000');
    }
    expect(await pins.check('2468'), PinCheckResult.correct);
    // 4 more wrong tries don't lock it: the count started over.
    for (var i = 0; i < OwnerPinService.maxAttempts - 1; i++) {
      expect(await pins.check('0000'), PinCheckResult.wrong);
    }
    expect(pins.lockoutRemaining, isNull);
  });

  test(
    'setting the PIN, unlocks and wrong PINs go to the activity log',
    () async {
      final pins = service();
      await pins.setFirstPin('2468');
      await pins.check('2468');
      for (var i = 0; i < OwnerPinService.maxAttempts; i++) {
        await pins.check('0000');
      }
      // Refused during the lockout: the PIN isn't checked, so not logged.
      await pins.check('2468');

      final log = await db.getAuditLog(
        from: DateTime(2000),
        to: DateTime(2100),
      );
      final oldestFirst = [
        for (final e in log.reversed) (e.action, e.actor, e.details),
      ];
      expect(oldestFirst, [
        (AuditAction.ownerPinSet, AuditActor.owner, ''),
        (AuditAction.ownerUnlocked, AuditActor.owner, ''),
        (AuditAction.pinFailed, AuditActor.cashier, 'Attempt 1 of 5'),
        (AuditAction.pinFailed, AuditActor.cashier, 'Attempt 2 of 5'),
        (AuditAction.pinFailed, AuditActor.cashier, 'Attempt 3 of 5'),
        (AuditAction.pinFailed, AuditActor.cashier, 'Attempt 4 of 5'),
        (
          AuditAction.pinFailed,
          AuditActor.cashier,
          'Attempt 5 of 5, locked for 30 seconds',
        ),
      ]);
      // The PIN itself is never written to the log.
      expect(log.any((e) => e.details.contains('0000')), isFalse);
    },
  );

  test('approving an action: wrong PINs say what for, and a correct PIN '
      'is not logged as an unlock', () async {
    final pins = service();
    await pins.setFirstPin('2468');
    expect(
      await pins.check('1111', approving: 'Void order #0024'),
      PinCheckResult.wrong,
    );
    expect(
      await pins.check('2468', approving: 'Void order #0024'),
      PinCheckResult.correct,
    );

    final log = await db.getAuditLog(from: DateTime(2000), to: DateTime(2100));
    expect(
      [for (final e in log.reversed) (e.action, e.details)],
      [
        (AuditAction.ownerPinSet, ''),
        (AuditAction.pinFailed, 'Void order #0024: Attempt 1 of 5'),
      ],
    );
  });
}
