import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pos_flutter/models/audit_entry.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/models/staff_member.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/staff_service.dart';

void main() {
  late Directory tempDir;
  late String dbPath;
  late DatabaseService db;

  /// A clock the test moves by hand.
  var now = DateTime(2026, 12, 6, 9);

  /// Recovery codes handed out in order, so the tests know them.
  const codes = ['AAAA-BBBB-CCCC', 'DDDD-EEEE-FFFF', 'GGGG-HHHH-JJJJ'];
  var nextCode = 0;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pos_staff_test');
    dbPath = '${tempDir.path}${Platform.pathSeparator}pos.db';
    db = DatabaseService(factory: databaseFactoryFfi, path: dbPath);
    now = DateTime(2026, 12, 6, 9);
    nextCode = 0;
  });

  tearDown(() async {
    await db.close();
    await tempDir.delete(recursive: true);
  });

  StaffService service() => StaffService(
    db,
    clock: () => now,
    newRecoveryCode: () => codes[nextCode++],
  );

  Future<List<AuditEntry>> oldestFirstLog() async => (await db.getAuditLog(
    from: DateTime(2000),
    to: DateTime(2100),
  )).reversed.toList();

  /// Owner Maria (PIN 2468) and cashier Ana (PIN 1357), nobody signed in.
  Future<(StaffService, StaffMember, StaffMember)> maryAndAna() async {
    final staff = service();
    await staff.setUpOwner(name: 'Maria', pin: '2468');
    final ana = await staff.addCashier(name: 'Ana', pin: '1357');
    return (staff, (await staff.owner())!, ana);
  }

  Sale latteSale() => Sale(
    createdAt: DateTime(2026, 12, 7, 15),
    subtotal: 15000,
    total: 15000,
    items: const [
      SaleItem(
        menuItemId: 'cof-latte',
        name: 'Latte',
        unitPrice: 15000,
        quantity: 1,
      ),
    ],
    payment: const Payment.cash(cashReceived: 20000, changeAmount: 5000),
  );

  group('setting up the owner', () {
    test('no owner at first; setup returns the recovery code, does not sign '
        'in, and stores only hashes', () async {
      final staff = service();
      expect(await staff.hasOwner(), isFalse);

      final code = await staff.setUpOwner(name: '  Maria ', pin: '2468');
      expect(code, 'AAAA-BBBB-CCCC');
      expect(staff.current, isNull);
      expect(db.signedInStaffId, isNull);

      final owner = (await staff.owner())!;
      expect(owner.name, 'Maria');
      expect(owner.isOwner, isTrue);
      expect(await staff.hasRecoveryCode(), isTrue);

      final pinHash = await db.getStaffPinHash(owner.id);
      expect(pinHash, startsWith('pbkdf2-sha256\$'));
      expect(pinHash, isNot(contains('2468')));
      expect(await db.getRecoveryHash(), isNot(contains('AAAA')));

      // Survives a restart.
      await db.close();
      db = DatabaseService(factory: databaseFactoryFfi, path: dbPath);
      final again = service();
      expect(
        await again.signIn((await again.owner())!, '2468'),
        PinCheckResult.correct,
      );
    });

    test('only once, with a 4–6 digit PIN and a name', () async {
      final staff = service();
      expect(
        () => staff.setUpOwner(name: 'Maria', pin: '12'),
        throwsArgumentError,
      );
      expect(
        () => staff.setUpOwner(name: 'Maria', pin: '12ab'),
        throwsArgumentError,
      );
      await expectLater(
        staff.setUpOwner(name: '  ', pin: '2468'),
        throwsArgumentError,
      );
      expect(await staff.hasOwner(), isFalse);

      await staff.setUpOwner(name: 'Maria', pin: '2468');
      // "Setting it up again" can't replace the owner.
      await expectLater(
        staff.setUpOwner(name: 'Someone', pin: '1111'),
        throwsStateError,
      );
      expect(await staff.checkOwnerPin('2468'), PinCheckResult.correct);
    });
  });

  group('signing in', () {
    test('the right PIN signs in and stamps the database; Lock signs '
        'out', () async {
      final (staff, owner, ana) = await maryAndAna();

      expect(await staff.signIn(ana, '2468'), PinCheckResult.wrong);
      expect(staff.current, isNull);

      expect(await staff.signIn(ana, '1357'), PinCheckResult.correct);
      expect(staff.current, ana);
      expect(db.signedInStaffId, ana.id);

      await staff.lock();
      expect(staff.current, isNull);
      expect(db.signedInStaffId, isNull);

      expect(await staff.signIn(owner, '2468'), PinCheckResult.correct);
      expect(staff.current!.isOwner, isTrue);
    });

    test('5 wrong PINs lock it for 30 seconds, then it works again', () async {
      final (staff, _, ana) = await maryAndAna();

      for (var i = 0; i < StaffService.maxAttempts; i++) {
        expect(await staff.signIn(ana, '0000'), PinCheckResult.wrong);
      }
      expect(staff.lockoutRemaining, const Duration(seconds: 30));

      // Even the right PIN is refused while locked, for anyone.
      now = now.add(const Duration(seconds: 29));
      expect(await staff.signIn(ana, '1357'), PinCheckResult.lockedOut);
      expect(await staff.checkOwnerPin('2468'), PinCheckResult.lockedOut);

      now = now.add(const Duration(seconds: 1));
      expect(staff.lockoutRemaining, isNull);
      expect(await staff.signIn(ana, '1357'), PinCheckResult.correct);
    });

    test('a correct PIN resets the count of wrong ones', () async {
      final (staff, _, ana) = await maryAndAna();
      for (var i = 0; i < StaffService.maxAttempts - 1; i++) {
        await staff.signIn(ana, '0000');
      }
      expect(await staff.signIn(ana, '1357'), PinCheckResult.correct);
      for (var i = 0; i < StaffService.maxAttempts - 1; i++) {
        expect(await staff.checkOwnerPin('0000'), PinCheckResult.wrong);
      }
      expect(staff.lockoutRemaining, isNull);
    });

    test('sign-ins, locks, unlocks and wrong PINs go to the activity log, '
        'never the PIN', () async {
      final (staff, owner, ana) = await maryAndAna();
      await staff.signIn(ana, '0000');
      await staff.signIn(ana, '1357');
      await staff.checkOwnerPin('2468');
      await staff.checkOwnerPin('1111', approving: 'Void order #0024');
      await staff.checkOwnerPin('2468', approving: 'Void order #0024');
      await staff.lock();

      final log = await oldestFirstLog();
      expect(
        [for (final e in log) (e.action, e.actor, e.details, e.cashierName)],
        [
          (AuditAction.ownerPinSet, AuditActor.owner, 'Maria', null),
          (AuditAction.staffAdded, AuditActor.owner, 'Ana', null),
          (
            AuditAction.pinFailed,
            AuditActor.cashier,
            'Sign in as Ana: Attempt 1 of 5',
            null,
          ),
          (AuditAction.signedIn, AuditActor.cashier, 'Ana', 'Ana'),
          // Ana's session, unlocked with the owner PIN.
          (AuditAction.ownerUnlocked, AuditActor.owner, '', 'Ana'),
          (
            AuditAction.pinFailed,
            AuditActor.cashier,
            'Void order #0024: Attempt 1 of 5',
            'Ana',
          ),
          // A correct approval isn't logged as an unlock: the void logs
          // itself.
          (AuditAction.locked, AuditActor.cashier, 'Ana', 'Ana'),
        ],
      );
      expect(log.any((e) => e.details.contains('1357')), isFalse);
      expect(log.any((e) => e.details.contains('2468')), isFalse);
      expect(owner.isOwner, isTrue);
    });
  });

  group('managing staff', () {
    test('names are trimmed and must be unique, ignoring capitals', () async {
      final (staff, owner, ana) = await maryAndAna();
      expect(await staff.nameError('  '), 'Enter a name.');
      expect(await staff.nameError('ana'), 'Ana already has a profile.');
      expect(await staff.nameError('MARIA'), 'Maria already has a profile.');
      expect(await staff.nameError('Ben'), isNull);
      expect(await staff.nameError('A' * 31), isNotNull);
      // Keeping your own name while renaming is fine.
      expect(await staff.nameError('ANA', except: ana), isNull);
      await expectLater(
        staff.addCashier(name: 'ana', pin: '1111'),
        throwsArgumentError,
      );
      expect((await staff.allStaff()).map((m) => m.name), ['Maria', 'Ana']);
      expect(owner.name, 'Maria');
    });

    test('renaming the signed-in person updates who is shown', () async {
      final (staff, _, ana) = await maryAndAna();
      await staff.signIn(ana, '1357');
      await staff.rename(ana, 'Ana Reyes');
      expect(staff.current!.name, 'Ana Reyes');
      expect(staff.current!.id, ana.id);
      final log = await oldestFirstLog();
      expect(log.last.action, AuditAction.staffRenamed);
      expect(log.last.details, 'Ana → Ana Reyes');
    });

    test('an inactive cashier is hidden from the lock screen and cannot sign '
        'in; the owner cannot be turned off', () async {
      final (staff, owner, ana) = await maryAndAna();
      await staff.setActive(ana, false);

      expect((await staff.activeStaff()).map((m) => m.name), ['Maria']);
      final inactiveAna = (await staff.allStaff()).last;
      expect(inactiveAna.isActive, isFalse);
      expect(await staff.signIn(inactiveAna, '1357'), PinCheckResult.wrong);

      await staff.setActive(inactiveAna, true);
      expect(await staff.activeStaff(), hasLength(2));
      expect(() => staff.setActive(owner, false), throwsArgumentError);
    });

    test("resetting a cashier's PIN replaces the old one", () async {
      final (staff, _, ana) = await maryAndAna();
      await staff.resetCashierPin(ana, '8642');
      expect(await staff.signIn(ana, '1357'), PinCheckResult.wrong);
      expect(await staff.signIn(ana, '8642'), PinCheckResult.correct);
    });

    test('changing the owner PIN gives a new recovery code', () async {
      final (staff, _, _) = await maryAndAna();
      final code = await staff.changeOwnerPin('9753');
      expect(code, 'DDDD-EEEE-FFFF');
      expect(await staff.checkOwnerPin('2468'), PinCheckResult.wrong);
      expect(await staff.checkOwnerPin('9753'), PinCheckResult.correct);
      // The first code stopped working, the new one works.
      expect(
        await staff.checkRecoveryCode('AAAA-BBBB-CCCC'),
        PinCheckResult.wrong,
      );
      expect(
        await staff.checkRecoveryCode('dddd eeee ffff'),
        PinCheckResult.correct,
      );
    });
  });

  group('forgotten owner PIN', () {
    test('the recovery code sets a new PIN and gives a new code; the old PIN '
        'and code stop working', () async {
      final (staff, owner, _) = await maryAndAna();

      expect(
        await staff.recoverOwnerPin(code: 'ZZZZ-ZZZZ-ZZZZ', newPin: '1111'),
        isNull,
      );
      expect(await staff.checkOwnerPin('2468'), PinCheckResult.correct);

      final newCode = await staff.recoverOwnerPin(
        code: 'aaaabbbbcccc',
        newPin: '9999',
      );
      expect(newCode, 'DDDD-EEEE-FFFF');
      // It doesn't sign in by itself (the lock screen shows the code
      // first), and leaves nobody stamped on the database.
      expect(staff.current, isNull);
      expect(db.signedInStaffId, isNull);

      expect(await staff.checkOwnerPin('2468'), PinCheckResult.wrong);
      expect(await staff.signIn(owner, '9999'), PinCheckResult.correct);
      expect(
        await staff.checkRecoveryCode('AAAA-BBBB-CCCC'),
        PinCheckResult.wrong,
      );

      // Logged as the owner, with the wrong code before it.
      final log = await oldestFirstLog();
      final recovered = log.firstWhere(
        (e) => e.action == AuditAction.ownerPinRecovered,
      );
      expect(recovered.cashierName, 'Maria');
      expect(recovered.actor, AuditActor.owner);
      expect(
        log.any(
          (e) =>
              e.action == AuditAction.pinFailed &&
              e.details.startsWith('Recovery code'),
        ),
        isTrue,
      );
      expect(log.any((e) => e.details.contains('AAAA')), isFalse);
    });

    test('wrong codes count toward the lockout', () async {
      final (staff, _, _) = await maryAndAna();
      for (var i = 0; i < StaffService.maxAttempts; i++) {
        await staff.checkRecoveryCode('ZZZZ-ZZZZ-ZZZZ');
      }
      expect(
        await staff.checkRecoveryCode('AAAA-BBBB-CCCC'),
        PinCheckResult.lockedOut,
      );
    });

    test('an owner from before recovery codes can create one', () async {
      await maryAndAna();
      // Like an upgraded tablet: the upgrade leaves recovery_hash NULL.
      await db.close();
      final raw = await databaseFactoryFfi.openDatabase(dbPath);
      await raw.update('staff', {'recovery_hash': null});
      await raw.close();
      db = DatabaseService(factory: databaseFactoryFfi, path: dbPath);
      final staff = service();
      expect(await staff.hasRecoveryCode(), isFalse);

      expect(await staff.createRecoveryCode(), 'DDDD-EEEE-FFFF');
      expect(await staff.hasRecoveryCode(), isTrue);
      expect(
        await staff.checkRecoveryCode('DDDD-EEEE-FFFF'),
        PinCheckResult.correct,
      );
    });
  });

  test('the signed-in cashier is recorded on sales, voids and the log; '
      'nobody after Lock', () async {
    final (staff, _, ana) = await maryAndAna();
    await staff.signIn(ana, '1357');

    final id = await db.insertSale(latteSale());
    expect((await db.getSale(id))!.cashierName, 'Ana');

    await db.reverseSale(
      saleId: id,
      type: ReversalType.voidSale,
      reason: ReversalReason.wrongItem,
    );
    final voided = (await db.getSale(id))!;
    expect(voided.cashierName, 'Ana');
    expect(voided.reversal!.cashierName, 'Ana');
    final log = await oldestFirstLog();
    expect(log.last.action, AuditAction.saleVoided);
    expect(log.last.cashierName, 'Ana');

    // A later rename shows on old sales too (they store the id).
    await staff.rename(ana, 'Ana R.');
    expect((await db.getSale(id))!.cashierName, 'Ana R.');

    await staff.lock();
    final afterLock = await db.insertSale(latteSale());
    expect((await db.getSale(afterLock))!.cashierName, isNull);
  });
}
