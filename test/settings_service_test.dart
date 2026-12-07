import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pos_flutter/config/store_settings.dart';
import 'package:pos_flutter/models/app_settings.dart';
import 'package:pos_flutter/models/audit_entry.dart';
import 'package:pos_flutter/models/store_info.dart';
import 'package:pos_flutter/services/audit_details.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/settings_service.dart';
import 'package:pos_flutter/services/staff_service.dart';

const kapeKanto = AppSettings(
  store: StoreInfo(
    name: 'Kape Kanto',
    address: '12 Rizal St., Quezon City',
    contact: '0917 123 4567',
    tin: '123-456-789-000',
  ),
  receipt: ReceiptSettings(
    footer: 'Salamat po!',
    showAddress: false,
    showContact: true,
    paperWidth: PaperWidth.mm80,
  ),
  vatRegistered: true,
);

void main() {
  group('AppSettings', () {
    test('a new install uses the defaults', () {
      expect(AppSettings.fromMap(const {}), AppSettings.defaults);
      expect(AppSettings.defaults.store, defaultStoreInfo);
      expect(AppSettings.defaults.receipt.paperWidth, PaperWidth.mm58);
      expect(AppSettings.defaults.receipt.showAddress, isTrue);
      // VAT-registered is off until the owner turns it on.
      expect(AppSettings.defaults.vatRegistered, isFalse);
    });

    test('toMap and fromMap give back the same settings', () {
      final map = kapeKanto.toMap();
      expect(map[AppSettings.receiptShowAddressKey], '0');
      expect(map[AppSettings.receiptPaperWidthKey], '80');
      expect(map[AppSettings.vatRegisteredKey], '1');
      expect(AppSettings.fromMap(map), kapeKanto);
    });

    test('other keys (the owner PIN) are ignored; an unknown paper width '
        'falls back to 58mm', () {
      final settings = AppSettings.fromMap({
        'owner_pin_hash': 'pbkdf2-sha256\$...',
        AppSettings.storeNameKey: 'Kape Kanto',
        AppSettings.receiptPaperWidthKey: '112',
      });
      expect(settings.store.name, 'Kape Kanto');
      expect(settings.store.address, defaultStoreInfo.address);
      expect(settings.receipt.paperWidth, PaperWidth.mm58);
    });
  });

  group('StoreInfo checks', () {
    test('the store name is required', () {
      expect(StoreInfo.nameError(''), isNotNull);
      expect(StoreInfo.nameError('   '), isNotNull);
      expect(StoreInfo.nameError('Kape Kanto'), isNull);
    });

    test('a TIN is optional; when given it has 9, 12 or 14 digits', () {
      expect(StoreInfo.tinError(''), isNull);
      expect(StoreInfo.tinError('123-456-789'), isNull);
      expect(StoreInfo.tinError('123-456-789-000'), isNull);
      expect(StoreInfo.tinError('123 456 789 00000'), isNull);
      expect(StoreInfo.tinError('123456789000'), isNull);

      expect(StoreInfo.tinError('123-456'), isNotNull); // too short
      expect(StoreInfo.tinError('123-456-789-0'), isNotNull); // 10 digits
      expect(StoreInfo.tinError('TIN 123-456-789'), isNotNull); // letters
      expect(StoreInfo.tinError('-123456789'), isNotNull); // starts with -
    });
  });

  group('describeSettingsChanges', () {
    test('nothing changed gives null', () {
      expect(describeSettingsChanges(kapeKanto, kapeKanto), isNull);
    });

    test('lists each change with the old and new value', () {
      final after = kapeKanto.copyWith(
        store: kapeKanto.store.copyWith(name: 'Kape Kanto 2', tin: ''),
        receipt: kapeKanto.receipt.copyWith(
          showAddress: true,
          paperWidth: PaperWidth.mm58,
        ),
        vatRegistered: false,
      );
      expect(
        describeSettingsChanges(kapeKanto, after),
        'Store name: "Kape Kanto" → "Kape Kanto 2"; '
        'TIN: "123-456-789-000" → ""; '
        'Show address: off → on; '
        'Paper width: 80mm → 58mm; '
        'VAT-registered: on → off',
      );
    });
  });

  group('SettingsService', () {
    late Directory tempDir;
    late String dbPath;
    late DatabaseService db;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('pos_settings_test');
      dbPath = '${tempDir.path}${Platform.pathSeparator}pos.db';
      db = DatabaseService(
        factory: databaseFactoryFfi,
        path: dbPath,
        clock: () => DateTime(2026, 12, 7, 10),
      );
    });

    tearDown(() async {
      await db.close();
      await tempDir.delete(recursive: true);
    });

    Future<List<AuditEntry>> settingsLog() async {
      final entries = await db.getAuditLog(
        from: DateTime(2026),
        to: DateTime(2027),
      );
      return [
        for (final entry in entries)
          if (entry.action == AuditAction.settingsChanged) entry,
      ];
    }

    test('loads the defaults on a new install', () async {
      final service = SettingsService(db);
      await service.load();
      expect(service.current, AppSettings.defaults);
    });

    test('saved settings survive a restart', () async {
      final service = SettingsService(db);
      await service.load();
      expect(await service.save(kapeKanto), isTrue);
      expect(service.current, kapeKanto);

      await db.close();
      db = DatabaseService(factory: databaseFactoryFfi, path: dbPath);
      final reopened = SettingsService(db);
      await reopened.load();
      expect(reopened.current, kapeKanto);
    });

    test('each save writes one activity log entry with what changed; '
        'saving without changes writes nothing', () async {
      final service = SettingsService(db);
      await service.load();

      final renamed = AppSettings.defaults.copyWith(
        store: AppSettings.defaults.store.copyWith(name: 'Kape Kanto'),
      );
      await service.save(renamed);
      expect(await service.save(renamed), isFalse);

      final log = await settingsLog();
      expect(log, hasLength(1));
      expect(log.single.actor, AuditActor.owner);
      expect(
        log.single.details,
        'Store name: "Your Store Name" → "Kape Kanto"',
      );
    });

    test('saving settings leaves the owner PIN alone', () async {
      await StaffService(db).setUpOwner(name: 'Maria', pin: '2468');
      final service = SettingsService(db);
      await service.load();
      await service.save(kapeKanto);

      expect(
        await StaffService(db).checkOwnerPin('2468'),
        PinCheckResult.correct,
      );
      final log = await settingsLog();
      expect(log.single.details, isNot(contains('pbkdf2')));
    });

    test('the settings listeners hear about a save', () async {
      final service = SettingsService(db);
      await service.load();
      var heard = 0;
      service.settings.addListener(() => heard++);
      await service.save(kapeKanto);
      expect(heard, 1);
    });
  });
}
