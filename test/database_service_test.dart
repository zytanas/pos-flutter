import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/sample_menu.dart';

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
}
