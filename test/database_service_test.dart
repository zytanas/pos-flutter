import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/sample_menu.dart';

/// Builds a database exactly as version 1 of the app (phase 2) left it,
/// with one menu item and one sale already in it.
///
/// The SQL is copied from the phase 2 `_onCreate` on purpose and must never
/// change: it stands for the database already on a customer's tablet.
Future<void> createVersion1Database(String path) async {
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE menu_items (
            id         TEXT PRIMARY KEY,
            name       TEXT NOT NULL,
            price      INTEGER NOT NULL,
            category   TEXT NOT NULL,
            sort_order INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE sales (
            id         INTEGER PRIMARY KEY AUTOINCREMENT,
            created_at INTEGER NOT NULL,
            subtotal   INTEGER NOT NULL,
            total      INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE sale_items (
            id           INTEGER PRIMARY KEY AUTOINCREMENT,
            sale_id      INTEGER NOT NULL REFERENCES sales(id),
            menu_item_id TEXT NOT NULL,
            name         TEXT NOT NULL,
            unit_price   INTEGER NOT NULL,
            quantity     INTEGER NOT NULL,
            line_total   INTEGER NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_sale_items_sale_id ON sale_items(sale_id)',
        );
        await db.execute(
          'CREATE INDEX idx_sales_created_at ON sales(created_at)',
        );
      },
    ),
  );

  // The owner's own menu item (not the sample menu), to prove the upgrade
  // doesn't wipe or re-seed the menu.
  await db.insert('menu_items', {
    'id': 'own-kape',
    'name': 'Kapeng Barako',
    'price': 9000,
    'category': 'Coffee',
    'sort_order': 0,
  });
  await db.insert('sales', {
    'id': 1,
    'created_at': DateTime(2026, 11, 30, 8, 15).millisecondsSinceEpoch,
    'subtotal': 18000,
    'total': 18000,
  });
  await db.insert('sale_items', {
    'sale_id': 1,
    'menu_item_id': 'own-kape',
    'name': 'Kapeng Barako',
    'unit_price': 9000,
    'quantity': 2,
    'line_total': 18000,
  });
  await db.close();
}

/// Opens the file without running any upgrade, to look at it directly.
Future<Database> openRaw(String path) {
  return databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(readOnly: true),
  );
}

/// The `sales` columns as "name type notnull default" lines, for comparing
/// two databases' table layouts.
Future<List<String>> salesColumns(String path) async {
  final db = await openRaw(path);
  final rows = await db.rawQuery('PRAGMA table_info(sales)');
  await db.close();
  return [
    for (final row in rows)
      '${row['name']} ${row['type']} ${row['notnull']} ${row['dflt_value']}',
  ];
}

void main() {
  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    // A real database file in a temporary folder, so we can close and
    // reopen it like the app does between launches.
    tempDir = await Directory.systemTemp.createTemp('pos_db_test');
    dbPath = '${tempDir.path}${Platform.pathSeparator}pos.db';
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  DatabaseService openDb() =>
      DatabaseService(factory: databaseFactoryFfi, path: dbPath);

  test(
    'first launch seeds the sample menu, in order, with centavo prices',
    () async {
      final db = openDb();
      final items = await db.getMenuItems();

      expect(items.length, sampleMenu.length);
      expect(items.first.name, 'Americano');
      expect(items.first.price, 12000); // ₱120.00
      expect(items.map((item) => item.id), sampleMenu.map((item) => item.id));
      await db.close();
    },
  );

  test('reopening the database does not seed the menu again', () async {
    final first = openDb();
    await first.getMenuItems();
    await first.close();

    final second = openDb();
    expect((await second.getMenuItems()).length, sampleMenu.length);
    await second.close();
  });

  test(
    'insertSale saves the sale with its items, and it survives a restart',
    () async {
      final db = openDb();
      final sale = Sale(
        createdAt: DateTime(2026, 12, 6, 9, 30),
        subtotal: 34500,
        total: 34500,
        items: const [
          SaleItem(
            menuItemId: 'cof-latte',
            name: 'Café Latte',
            unitPrice: 14000,
            quantity: 2,
          ),
          SaleItem(
            menuItemId: 'pas-ensaymada',
            name: 'Ensaymada',
            unitPrice: 6500,
            quantity: 1,
          ),
        ],
      );

      final firstId = await db.insertSale(sale);
      final secondId = await db.insertSale(sale);
      expect(firstId, 1);
      expect(secondId, 2);
      await db.close();

      final reopened = openDb();
      final saved = await reopened.getSale(firstId);
      expect(saved, isNotNull);
      expect(saved!.id, 1);
      expect(saved.createdAt, DateTime(2026, 12, 6, 9, 30));
      expect(saved.total, 34500);
      expect(saved.items.map((item) => item.name), ['Café Latte', 'Ensaymada']);
      expect(saved.items.first.unitPrice, 14000);
      expect(saved.items.first.lineTotal, 28000);

      expect(await reopened.getSale(999), isNull);
      await reopened.close();
    },
  );

  test('payment and discount details are saved and read back', () async {
    final db = openDb();
    final cashId = await db.insertSale(
      Sale(
        createdAt: DateTime(2026, 12, 6, 10),
        subtotal: 34500,
        total: 27600,
        items: const [
          SaleItem(
            menuItemId: 'pas-ensaymada',
            name: 'Ensaymada',
            unitPrice: 6500,
            quantity: 1,
          ),
        ],
        payment: const Payment.cash(cashReceived: 30000, changeAmount: 2400),
        discount: const Discount(
          type: DiscountType.seniorCitizen,
          amount: 6900,
          customerName: 'Lola Remedios',
          idNumber: 'SC-12345',
        ),
      ),
    );
    final gcashId = await db.insertSale(
      Sale(
        createdAt: DateTime(2026, 12, 6, 10, 5),
        subtotal: 6500,
        total: 6500,
        items: const [],
        payment: const Payment.gcash(gcashReference: '1029384756'),
      ),
    );
    await db.close();

    final reopened = openDb();
    final cash = (await reopened.getSale(cashId))!;
    expect(cash.total, 27600);
    expect(cash.payment!.method, PaymentMethod.cash);
    expect(cash.payment!.cashReceived, 30000);
    expect(cash.payment!.changeAmount, 2400);
    expect(cash.payment!.gcashReference, isNull);
    expect(cash.discount!.type, DiscountType.seniorCitizen);
    expect(cash.discountAmount, 6900);
    expect(cash.discount!.customerName, 'Lola Remedios');
    expect(cash.discount!.idNumber, 'SC-12345');

    final gcash = (await reopened.getSale(gcashId))!;
    expect(gcash.payment!.method, PaymentMethod.gcash);
    expect(gcash.payment!.cashReceived, isNull);
    expect(gcash.payment!.changeAmount, 0);
    expect(gcash.payment!.gcashReference, '1029384756');
    expect(gcash.discount, isNull);
    expect(gcash.discountAmount, 0);
    await reopened.close();
  });

  group('upgrade from version 1', () {
    test('keeps existing sales and menu, and adds the new columns', () async {
      await createVersion1Database(dbPath);

      // Opening with the current app runs the upgrade.
      final db = openDb();

      // The owner's menu is untouched and the sample menu is NOT added.
      final menu = await db.getMenuItems();
      expect(menu.map((item) => item.name), ['Kapeng Barako']);

      // The old sale is all there. Its payment is unknown (null), and it
      // had no discount.
      final oldSale = (await db.getSale(1))!;
      expect(oldSale.createdAt, DateTime(2026, 11, 30, 8, 15));
      expect(oldSale.total, 18000);
      expect(oldSale.items.single.name, 'Kapeng Barako');
      expect(oldSale.items.single.quantity, 2);
      expect(oldSale.payment, isNull);
      expect(oldSale.discount, isNull);
      expect(oldSale.discountAmount, 0);

      // New sales get the next order number and save payment details.
      final newId = await db.insertSale(
        Sale(
          createdAt: DateTime(2026, 12, 6, 9),
          subtotal: 9000,
          total: 7200,
          items: const [],
          payment: const Payment.cash(cashReceived: 10000, changeAmount: 2800),
          discount: const Discount(
            type: DiscountType.pwd,
            amount: 1800,
            customerName: 'Juan dela Cruz',
            idNumber: 'PWD-0001',
          ),
        ),
      );
      expect(newId, 2);
      final newSale = (await db.getSale(newId))!;
      expect(newSale.payment!.changeAmount, 2800);
      expect(newSale.discount!.type, DiscountType.pwd);
      await db.close();

      // The file now says version 2, so the upgrade won't run again.
      final raw = await openRaw(dbPath);
      expect(await raw.getVersion(), 2);
      await raw.close();
    });

    test('ends with the same sales columns as a fresh install', () async {
      await createVersion1Database(dbPath);
      final db = openDb();
      await db.getMenuItems(); // runs the upgrade
      await db.close();
      final upgraded = await salesColumns(dbPath);

      final freshPath = '${tempDir.path}${Platform.pathSeparator}fresh.db';
      final fresh = DatabaseService(
        factory: databaseFactoryFfi,
        path: freshPath,
      );
      await fresh.getMenuItems(); // creates the database
      await fresh.close();

      expect(upgraded, await salesColumns(freshPath));
      expect(upgraded, contains('discount_amount INTEGER 1 0'));
      expect(upgraded, contains('gcash_reference TEXT 0 null'));
    });
  });
}
