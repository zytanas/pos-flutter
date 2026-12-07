import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pos_flutter/models/audit_entry.dart';
import 'package:pos_flutter/models/backup_info.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/models/staff_member.dart';
import 'package:pos_flutter/services/backup_service.dart';
import 'package:pos_flutter/services/database_service.dart';

// The frozen old-version databases from the upgrade tests.
import 'database_service_test.dart' as fixtures;

void main() {
  late Directory tempDir;
  late String dbPath;
  late DatabaseService db;

  /// A clock the test moves by hand: Monday, Dec 7, 2026, 3:30 PM.
  var now = DateTime(2026, 12, 7, 15, 30);

  /// What the fake share sheet answers, and the files it was given.
  var shareAnswer = true;
  late List<String> shared;

  /// What the fake file picker returns (null = cancelled).
  String? pickedPath;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pos_backup_test');
    dbPath = p.join(tempDir.path, 'pos.db');
    now = DateTime(2026, 12, 7, 15, 30);
    db = DatabaseService(
      factory: databaseFactoryFfi,
      path: dbPath,
      clock: () => now,
    );
    shareAnswer = true;
    shared = [];
    pickedPath = null;
  });

  tearDown(() async {
    await db.close();
    await tempDir.delete(recursive: true);
  });

  BackupService service({int keepFiles = 10}) => BackupService(
    db,
    keepFiles: keepFiles,
    share: (path) async {
      shared.add(path);
      return shareAnswer;
    },
    pick: () async {
      final path = pickedPath;
      return path == null ? null : File(path).openRead();
    },
  );

  Sale sale(DateTime at, int total) => Sale(
    createdAt: at,
    subtotal: total,
    total: total,
    items: [
      SaleItem(
        menuItemId: 'cof-latte',
        name: 'Latte',
        unitPrice: total,
        quantity: 1,
      ),
    ],
    payment: Payment.cash(cashReceived: total, changeAmount: 0),
  );

  Future<List<int>> saleTotals() async => [
    for (var id = 1; id <= 10; id++)
      if (await db.getSale(id) case final found?) found.total,
  ];

  group('backing up', () {
    test('makes a dated copy of everything and shares it', () async {
      await db.insertSale(sale(DateTime(2026, 12, 7, 9), 15000));
      final backups = service();

      expect(await backups.backUpAndShare(), isTrue);
      expect(shared, hasLength(1));
      expect(p.basename(shared.single), 'pos-backup-2026-12-07-1530.db');

      // The file is a full copy, marked with when it was made.
      final info = await backups.inspect(shared.single);
      expect(info.orderCount, 1);
      expect(info.createdAt, now);
      expect(info.lastOrderAt, DateTime(2026, 12, 7, 9));
      expect(info.databaseVersion, DatabaseService.version);

      // The mark is only in the copy, not in the app's own data.
      expect(await db.getSetting(backupCreatedAtKey), isNull);

      // Remembered and logged.
      expect(backups.lastBackupAt.value, now);
      final log = await db.getAuditLog(
        from: DateTime(2000),
        to: DateTime(2100),
      );
      expect(log.first.action, AuditAction.backupMade);
      expect(log.first.details, 'pos-backup-2026-12-07-1530.db');

      // And it survives a restart.
      final reloaded = service();
      await reloaded.load();
      expect(reloaded.lastBackupAt.value, now);

      // The app keeps working after the copy (it reopens by itself).
      expect(await saleTotals(), [15000]);
    });

    test('closing the share sheet does not count as a backup', () async {
      shareAnswer = false;
      final backups = service();
      expect(await backups.backUpAndShare(), isFalse);
      expect(backups.lastBackupAt.value, isNull);
      expect(await db.getSetting(BackupService.lastBackupKey), isNull);
    });

    test('keeps only the newest files in the app folder', () async {
      final backups = service(keepFiles: 2);
      for (final minute in [0, 1, 2]) {
        now = DateTime(2026, 12, 7, 16, minute);
        await backups.backUpAndShare();
      }
      final folder = await backups.backupsFolder();
      final names = [
        for (final file in folder.listSync()) p.basename(file.path),
      ]..sort();
      expect(names, [
        'pos-backup-2026-12-07-1601.db',
        'pos-backup-2026-12-07-1602.db',
      ]);
    });
  });

  group('the reminder', () {
    test('a new tablet without sales is not reminded', () async {
      final backups = service();
      await backups.load();
      expect(backups.reminderDue(now), isFalse);
    });

    test('never backed up: due 7 days after the first sale', () async {
      await db.insertSale(sale(DateTime(2026, 12, 1), 10000));
      final backups = service();
      await backups.load();
      expect(backups.reminderDue(DateTime(2026, 12, 7, 23)), isFalse);
      expect(backups.reminderDue(DateTime(2026, 12, 8)), isTrue);
      expect(backups.daysSinceLastBackup(now), isNull);
    });

    test('due 7 days after the last backup', () async {
      await db.insertSale(sale(DateTime(2026, 11, 1), 10000));
      final backups = service();
      await backups.backUpAndShare();
      expect(backups.reminderDue(now.add(const Duration(days: 6))), isFalse);
      expect(backups.reminderDue(now.add(const Duration(days: 7))), isTrue);
      expect(backups.daysSinceLastBackup(now.add(const Duration(days: 9))), 9);
    });
  });

  group('checking a file before restoring', () {
    Future<String> writeFile(String name, List<int> bytes) async {
      final file = File(p.join(tempDir.path, name));
      await file.writeAsBytes(bytes);
      return file.path;
    }

    test('a photo or text file is refused', () async {
      final backups = service();
      final text = await writeFile('notes.db', ('hello ' * 50).codeUnits);
      await expectLater(
        backups.inspect(text),
        throwsA(
          isA<BackupException>().having(
            (e) => e.message,
            'message',
            contains("isn't a backup from this app"),
          ),
        ),
      );
    });

    test('another app\'s database is refused', () async {
      final otherPath = p.join(tempDir.path, 'other.db');
      final other = await databaseFactoryFfi.openDatabase(
        otherPath,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: (db, _) => db.execute('CREATE TABLE notes (text TEXT)'),
        ),
      );
      await other.close();
      await expectLater(
        service().inspect(otherPath),
        throwsA(isA<BackupException>()),
      );
    });

    test('a damaged backup is refused', () async {
      final backups = service();
      await db.insertSale(sale(DateTime(2026, 12, 7, 9), 15000));
      await backups.backUpAndShare();
      // Cut the file in half, as a failed download would.
      final bytes = await File(shared.single).readAsBytes();
      final half = await writeFile(
        'half.db',
        bytes.sublist(0, bytes.length ~/ 2),
      );
      await expectLater(backups.inspect(half), throwsA(isA<BackupException>()));
    });

    test('a backup from a newer app version is refused', () async {
      final backups = service();
      await backups.backUpAndShare();
      final newer = await databaseFactoryFfi.openDatabase(
        shared.single,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await newer.setVersion(DatabaseService.version + 1);
      await newer.close();
      await expectLater(
        backups.inspect(shared.single),
        throwsA(
          isA<BackupException>().having(
            (e) => e.message,
            'message',
            contains('newer version of the app'),
          ),
        ),
      );
    });

    test('an old database (version 5) is fine: it is upgraded on '
        'restore', () async {
      final oldPath = p.join(tempDir.path, 'old.db');
      await fixtures.createVersion5Database(oldPath);
      final info = await service().inspect(oldPath);
      expect(info.databaseVersion, 5);
      expect(info.orderCount, 2);
      expect(info.createdAt, isNull); // not made by "Back up now"
    });
  });

  group('restoring', () {
    test('replaces the data, after saving the current data first', () async {
      final backups = service();
      await db.insertSale(sale(DateTime(2026, 12, 7, 9), 15000));
      await backups.backUpAndShare();
      final backupTime = now;

      // Later: another sale, then restore the earlier backup.
      now = DateTime(2026, 12, 8, 10);
      await db.insertSale(sale(DateTime(2026, 12, 8, 9), 9000));
      expect(await saleTotals(), [15000, 9000]);

      pickedPath = shared.single;
      final candidate = (await backups.pickBackup())!;
      expect(p.basename(candidate), 'restore-candidate.db');
      final info = await backups.inspect(candidate);
      expect(info.orderCount, 1);
      db.signedInStaffId = 'someone';

      final safetyName = await backups.restore(candidate, info);

      expect(await saleTotals(), [15000]);
      expect(safetyName, 'pos-before-restore-2026-12-08-1000.db');
      expect(db.signedInStaffId, isNull);
      // The picked copy is cleaned up.
      expect(File(candidate).existsSync(), isFalse);

      // The data from before the restore is in the safety copy.
      final folder = await backups.backupsFolder();
      final safety = await backups.inspect(p.join(folder.path, safetyName));
      expect(safety.orderCount, 2);

      // "Last backup" still means this tablet's last backup, and the
      // backup's own mark isn't left in the data.
      expect(backups.lastBackupAt.value, backupTime);
      expect(await db.getSetting(backupCreatedAtKey), isNull);

      final log = await db.getAuditLog(
        from: DateTime(2000),
        to: DateTime(2100),
      );
      expect(log.first.action, AuditAction.backupRestored);
      expect(
        log.first.details,
        'Backup of Dec 7, 2026 · 3:30 PM, 1 order. Data before the restore '
        'was saved as pos-before-restore-2026-12-08-1000.db',
      );
    });

    test('an old backup is upgraded as it is restored', () async {
      final oldPath = p.join(tempDir.path, 'old.db');
      await fixtures.createVersion5Database(oldPath);
      final backups = service();
      await db.getMenu(); // a fresh tablet, already at the latest version

      await backups.restore(oldPath, await backups.inspect(oldPath));

      expect((await db.getSale(1))!.status, SaleStatus.voided);
      final staff = await db.getStaff();
      expect(staff.single.role, StaffRole.owner); // the owner PIN moved
      await db.close();
      final raw = await databaseFactoryFfi.openDatabase(dbPath);
      expect(await raw.getVersion(), DatabaseService.version);
      await raw.close();
    });

    test('if the restore fails, the data is put back', () async {
      final backups = service();
      await db.insertSale(sale(DateTime(2026, 12, 7, 9), 15000));
      final missing = p.join(tempDir.path, 'gone.db');
      await expectLater(
        backups.restore(
          missing,
          const BackupInfo(
            databaseVersion: 7,
            createdAt: null,
            orderCount: 0,
            lastOrderAt: null,
          ),
        ),
        throwsA(
          isA<BackupException>().having(
            (e) => e.message,
            'message',
            contains('Your data was not changed'),
          ),
        ),
      );
      expect(await saleTotals(), [15000]);
    });

    test('choosing no file changes nothing', () async {
      expect(await service().pickBackup(), isNull);
    });
  });
}
