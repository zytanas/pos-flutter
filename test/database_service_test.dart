import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/menu_item.dart';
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

/// Builds a database exactly as version 2 of the app (phases 3–5) left it:
/// the version 1 tables plus the payment/discount columns on `sales`, with
/// a menu in three categories (including the old "Add-ons" items) and one
/// paid sale.
///
/// Like version 1 above, this SQL stands for a real tablet's database and
/// must never change.
Future<void> createVersion2Database(String path) async {
  await createVersion1Database(path);
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 2,
      onUpgrade: (db, oldVersion, newVersion) async {
        for (final column in [
          'payment_method TEXT',
          'cash_received INTEGER',
          'change_amount INTEGER',
          'discount_type TEXT',
          'discount_amount INTEGER NOT NULL DEFAULT 0',
          'discount_name TEXT',
          'discount_id_number TEXT',
          'gcash_reference TEXT',
        ]) {
          await db.execute('ALTER TABLE sales ADD COLUMN $column');
        }
      },
    ),
  );

  // More of the owner's menu. sort_order decides the order, not the order
  // of inserting: Pastries (1) comes before the Add-ons (2, 3).
  await db.insert('menu_items', {
    'id': 'add-oat',
    'name': 'Oat Milk',
    'price': 3500,
    'category': 'Add-ons',
    'sort_order': 3,
  });
  await db.insert('menu_items', {
    'id': 'pas-pandesal',
    'name': 'Pandesal',
    'price': 1000,
    'category': 'Pastries',
    'sort_order': 1,
  });
  await db.insert('menu_items', {
    'id': 'add-shot',
    'name': 'Extra Shot',
    'price': 3000,
    'category': 'Add-ons',
    'sort_order': 2,
  });
  await db.insert('sales', {
    'id': 2,
    'created_at': DateTime(2026, 12, 1, 9).millisecondsSinceEpoch,
    'subtotal': 12000,
    'total': 12000,
    'payment_method': 'gcash',
    'change_amount': 0,
    'gcash_reference': '555',
  });
  await db.insert('sale_items', {
    'sale_id': 2,
    'menu_item_id': 'add-oat',
    'name': 'Oat Milk',
    'unit_price': 3500,
    'quantity': 1,
    'line_total': 3500,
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

/// The whole table layout as text: every table's columns ("name type
/// notnull default primary-key"), its links to other tables and its
/// indexes. Two databases with the same layout give the same list.
Future<List<String>> schema(String path) async {
  final db = await openRaw(path);
  final tables = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table' "
    "AND name NOT LIKE 'sqlite_%' ORDER BY name",
  );
  final lines = <String>[];
  for (final table in tables) {
    final name = table['name'];
    for (final c in await db.rawQuery('PRAGMA table_info($name)')) {
      lines.add(
        '$name.${c['name']} ${c['type']} ${c['notnull']} '
        '${c['dflt_value']} pk${c['pk']}',
      );
    }
    for (final f in await db.rawQuery('PRAGMA foreign_key_list($name)')) {
      lines.add(
        '$name.${f['from']} -> ${f['table']}.${f['to']} '
        'on delete ${f['on_delete']}',
      );
    }
  }
  final indexes = await db.rawQuery(
    "SELECT tbl_name, name FROM sqlite_master WHERE type = 'index' "
    "AND name NOT LIKE 'sqlite_%' ORDER BY name",
  );
  for (final index in indexes) {
    lines.add('index ${index['name']} on ${index['tbl_name']}');
  }
  await db.close();
  return lines;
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

  test('first launch seeds the sample menu, in order', () async {
    final db = openDb();
    final menu = await db.getMenu();

    expect(menu.categories.map((c) => c.name), [
      'Coffee',
      'Non-Coffee',
      'Pastries',
    ]);
    expect(
      menu.items.map((item) => item.id),
      sampleMenu.items.map((item) => item.id),
    );
    expect(menu.addOns.map((a) => a.name), [
      'Extra shot',
      'Oat milk',
      'Vanilla syrup',
      'Warmed',
    ]);

    // A drink: two sizes with centavo prices, and its add-ons.
    final americano = menu.items.first;
    expect(americano.name, 'Americano');
    expect(americano.categoryId, 'coffee');
    expect(americano.sizes.map((s) => (s.name, s.price)), [
      ('Regular', 12000), // ₱120.00
      ('Large', 14000),
    ]);
    expect(americano.sizeSummary, 'Regular · Large');
    expect(menu.addOnsFor(americano).map((a) => a.name), [
      'Extra shot',
      'Oat milk',
      'Vanilla syrup',
    ]);
    expect(americano.isAvailable, isTrue);

    // A pastry: one unnamed size, so the tile shows the category instead.
    final ensaymada = menu.items.firstWhere((i) => i.name == 'Ensaymada');
    expect(ensaymada.sizes.single.price, 6500);
    expect(ensaymada.sizeSummary, isNull);
    expect(menu.categoryName(ensaymada.categoryId), 'Pastries');
    expect(menu.addOnsFor(ensaymada).single.price, 0); // Warmed
    await db.close();
  });

  test('reopening the database does not seed the menu again', () async {
    final first = openDb();
    await first.getMenu();
    await first.close();

    final second = openDb();
    final menu = await second.getMenu();
    expect(menu.items.length, sampleMenu.items.length);
    expect(menu.categories.length, sampleMenu.categories.length);
    await second.close();
  });

  test(
    'sold out and the new item order are saved, and tell listeners',
    () async {
      final db = openDb();
      final before = await db.getMenu();
      var changes = 0;
      db.menuRevision.addListener(() => changes++);

      await db.setItemAvailable('cof-cappuccino', isAvailable: false);
      expect(changes, 1);

      // Move the last item to the top.
      final ids = [for (final item in before.items) item.id];
      final reordered = [ids.last, ...ids.take(ids.length - 1)];
      await db.reorderMenuItems(reordered);
      expect(changes, 2);
      await db.close();

      // Both survive a restart.
      final again = openDb();
      final menu = await again.getMenu();
      expect(menu.items.map((item) => item.id), reordered);
      final cappuccino = menu.items.firstWhere((i) => i.id == 'cof-cappuccino');
      expect(cappuccino.isAvailable, isFalse);
      expect(menu.items.where((i) => !i.isAvailable), hasLength(1));
      // Sizes and add-ons are untouched.
      expect(cappuccino.sizes.length, 2);
      await again.close();
    },
  );

  group('editing menu items', () {
    test('addMenuItem gives a new id and puts the item last', () async {
      final db = openDb();
      await db.getMenu();
      var changes = 0;
      db.menuRevision.addListener(() => changes++);

      final saved = await db.addMenuItem(
        const MenuItem(
          id: '',
          name: 'Ube Latte',
          categoryId: 'non-coffee',
          sizes: [
            MenuSize(name: 'Regular', price: 15000),
            MenuSize(name: 'Large', price: 17000),
          ],
          addOnIds: ['addon-oat'],
        ),
      );
      expect(changes, 1);
      expect(saved.id, matches(RegExp(r'^item-[0-9a-f]{16}$')));
      await db.close();

      final again = openDb();
      final menu = await again.getMenu();
      final ube = menu.items.last;
      expect(ube.id, saved.id);
      expect(ube.name, 'Ube Latte');
      expect(ube.categoryId, 'non-coffee');
      expect(ube.sizes.map((s) => (s.name, s.price)), [
        ('Regular', 15000),
        ('Large', 17000),
      ]);
      expect(ube.addOnIds, ['addon-oat']);
      expect(ube.isAvailable, isTrue);
      expect(menu.items.length, sampleMenu.items.length + 1);
      await again.close();
    });

    test('updateMenuItem replaces name, category, sizes and add-ons, '
        'and keeps its place and sold out', () async {
      final db = openDb();
      final before = await db.getMenu();
      await db.setItemAvailable('cof-latte', isAvailable: false);
      var changes = 0;
      db.menuRevision.addListener(() => changes++);

      final latte = before.items.firstWhere((i) => i.id == 'cof-latte');
      await db.updateMenuItem(
        latte.copyWith(
          name: 'Iced Latte',
          categoryId: 'non-coffee',
          sizes: const [MenuSize(name: '16 oz', price: 15500)],
          addOnIds: const ['addon-vanilla'],
          // Ignored: sold out only changes with setItemAvailable.
          isAvailable: true,
        ),
      );
      expect(changes, 1);

      final menu = await db.getMenu();
      final updated = menu.items.firstWhere((i) => i.id == 'cof-latte');
      expect(updated.name, 'Iced Latte');
      expect(updated.categoryId, 'non-coffee');
      expect(updated.sizes.single.name, '16 oz');
      expect(updated.sizes.single.price, 15500);
      expect(updated.addOnIds, ['addon-vanilla']);
      expect(updated.isAvailable, isFalse);
      // Same place in the menu.
      expect(
        menu.items.map((i) => i.id).toList(),
        before.items.map((i) => i.id).toList(),
      );
      await db.close();
    });

    test('a missing item or an item without sizes is refused, and nothing '
        'changes', () async {
      final db = openDb();
      await db.getMenu();
      await expectLater(
        db.updateMenuItem(
          const MenuItem(
            id: 'gone',
            name: 'Gone',
            categoryId: 'coffee',
            sizes: [MenuSize(name: '', price: 100)],
          ),
        ),
        throwsStateError,
      );
      await expectLater(
        db.addMenuItem(
          const MenuItem(
            id: '',
            name: 'No sizes',
            categoryId: 'coffee',
            sizes: [],
          ),
        ),
        throwsArgumentError,
      );
      expect((await db.getMenu()).items.length, sampleMenu.items.length);
      await db.close();
    });

    test(
      'deleteMenuItem removes it with its sizes, but past sales stay',
      () async {
        final db = openDb();
        await db.getMenu();
        final saleId = await db.insertSale(
          Sale(
            createdAt: DateTime(2026, 12, 6, 9, 30),
            subtotal: 14000,
            total: 14000,
            items: const [
              SaleItem(
                menuItemId: 'cof-latte',
                name: 'Café Latte',
                unitPrice: 14000,
                quantity: 1,
              ),
            ],
          ),
        );

        await db.deleteMenuItem('cof-latte');

        final menu = await db.getMenu();
        expect(menu.items.any((i) => i.id == 'cof-latte'), isFalse);
        expect(menu.items.length, sampleMenu.items.length - 1);
        final sale = await db.getSale(saleId);
        expect(sale!.items.single.name, 'Café Latte');
        await db.close();

        // Its sizes and add-on links went with it (ON DELETE CASCADE).
        final raw = await databaseFactoryFfi.openDatabase(dbPath);
        for (final table in ['menu_item_sizes', 'menu_item_add_ons']) {
          final left = await raw.query(
            table,
            where: 'menu_item_id = ?',
            whereArgs: ['cof-latte'],
          );
          expect(left, isEmpty, reason: table);
        }
        await raw.close();
      },
    );
  });

  group('categories', () {
    test('add, rename, reorder; the order screen tabs follow', () async {
      final db = openDb();
      await db.getMenu();
      var changes = 0;
      db.menuRevision.addListener(() => changes++);

      final tea = await db.addCategory('Milk Tea');
      expect(tea.id, matches(RegExp(r'^cat-[0-9a-f]{16}$')));
      await db.renameCategory(tea.id, 'Milk Teas');
      await db.reorderCategories([tea.id, 'coffee', 'non-coffee', 'pastries']);
      expect(changes, 3);
      await db.close();

      final again = openDb();
      final menu = await again.getMenu();
      expect(menu.categories.map((c) => c.name), [
        'Milk Teas',
        'Coffee',
        'Non-Coffee',
        'Pastries',
      ]);
      // Items keep their category.
      expect(menu.categoryName(menu.items.first.categoryId), 'Coffee');
      await expectLater(again.renameCategory('nope', 'X'), throwsStateError);
      await again.close();
    });

    test('only an empty category can be deleted', () async {
      final db = openDb();
      await db.getMenu();
      await expectLater(db.deleteCategory('pastries'), throwsStateError);
      expect((await db.getMenu()).categories.length, 3);

      final empty = await db.addCategory('Seasonal');
      await db.deleteCategory(empty.id);
      final menu = await db.getMenu();
      expect(menu.categories.map((c) => c.name), [
        'Coffee',
        'Non-Coffee',
        'Pastries',
      ]);
      await db.close();
    });
  });

  group('add-ons', () {
    test(
      'add, edit, reorder and delete; items stop offering a deleted one',
      () async {
        final db = openDb();
        await db.getMenu();

        final pearls = await db.addAddOn(
          const AddOn(id: '', name: 'Pearls', price: 1500),
        );
        expect(pearls.id, matches(RegExp(r'^addon-[0-9a-f]{16}$')));
        await db.updateAddOn(
          const AddOn(id: 'addon-oat', name: 'Oat milk (Oatside)', price: 4000),
        );
        await db.reorderAddOns([
          pearls.id,
          'addon-shot',
          'addon-oat',
          'addon-vanilla',
          'addon-warmed',
        ]);
        var menu = await db.getMenu();
        expect(menu.addOns.map((a) => (a.name, a.price)), [
          ('Pearls', 1500),
          ('Extra shot', 4000),
          ('Oat milk (Oatside)', 4000),
          ('Vanilla syrup', 2500),
          ('Warmed', 0),
        ]);
        // The Americano still offers the renamed oat milk.
        expect(menu.items.first.addOnIds, contains('addon-oat'));

        await db.deleteAddOn('addon-oat');
        menu = await db.getMenu();
        expect(menu.addOns.any((a) => a.id == 'addon-oat'), isFalse);
        expect(menu.items.first.addOnIds, ['addon-shot', 'addon-vanilla']);

        await expectLater(
          db.addAddOn(const AddOn(id: '', name: 'Bad', price: -1)),
          throwsArgumentError,
        );
        await db.close();
      },
    );

    test('an old "Add-ons" category from version 2 moves to the add-on '
        'list; old sales stay', () async {
      await createVersion2Database(dbPath);
      final db = openDb();
      final before = await db.getMenu();
      final oldCategory = before.categories.firstWhere(
        (c) => c.name == 'Add-ons',
      );

      final created = await db.moveCategoryToAddOns(oldCategory.id);
      expect(created.map((a) => (a.name, a.price)), [
        ('Extra Shot', 3000),
        ('Oat Milk', 3500),
      ]);

      final menu = await db.getMenu();
      expect(menu.categories.map((c) => c.name), ['Coffee', 'Pastries']);
      expect(menu.items.map((i) => i.name), ['Kapeng Barako', 'Pandesal']);
      expect(menu.addOns.map((a) => a.name), ['Extra Shot', 'Oat Milk']);
      expect(menu.addOns.map((a) => a.id), created.map((a) => a.id));
      // The sale of an Oat Milk "item" is still there.
      expect((await db.getSale(2))!.items.single.name, 'Oat Milk');
      await db.close();
    });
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
      expect(saved.items.first.sizeName, isNull);
      expect(saved.items.first.addOns, isEmpty);

      expect(await reopened.getSale(999), isNull);
      await reopened.close();
    },
  );

  test('sizes and add-ons of sold items are saved and read back', () async {
    final db = openDb();
    SaleItem latte(int quantity) => SaleItem(
      menuItemId: 'cof-latte',
      name: 'Café Latte',
      sizeName: 'Large',
      addOns: const [
        SaleAddOn(name: 'Oat milk', price: 3500),
        SaleAddOn(name: 'Extra shot', price: 4000),
      ],
      unitPrice: 23500, // ₱160 + ₱35 + ₱40
      quantity: quantity,
    );
    // Two sales, so each line must get only its own add-ons back.
    await db.insertSale(
      Sale(
        createdAt: DateTime(2026, 12, 6, 9),
        subtotal: 23500,
        total: 23500,
        items: [latte(1)],
      ),
    );
    final id = await db.insertSale(
      Sale(
        createdAt: DateTime(2026, 12, 6, 10),
        subtotal: 53500,
        total: 53500,
        items: [
          latte(2),
          const SaleItem(
            menuItemId: 'pas-ensaymada',
            name: 'Ensaymada',
            unitPrice: 6500,
            quantity: 1,
          ),
        ],
      ),
    );
    await db.close();

    final reopened = openDb();
    final sale = (await reopened.getSale(id))!;
    final first = sale.items.first;
    expect(first.sizeName, 'Large');
    expect(first.addOns.map((a) => (a.name, a.price)), [
      ('Oat milk', 3500),
      ('Extra shot', 4000),
    ]);
    expect(first.lineTotal, 47000);
    expect(sale.items.last.sizeName, isNull);
    expect(sale.items.last.addOns, isEmpty);
    await reopened.close();
  });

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

      // Opening with the current app runs every upgrade step (1→2→3).
      final db = openDb();

      // The owner's menu is kept and the sample menu is NOT added. The item
      // keeps its price as its only size, and its category.
      final menu = await db.getMenu();
      final kape = menu.items.single;
      expect(kape.name, 'Kapeng Barako');
      expect(kape.sizes.single.price, 9000);
      expect(kape.sizes.single.name, '');
      expect(menu.categoryName(kape.categoryId), 'Coffee');
      expect(kape.isAvailable, isTrue);
      expect(menu.addOns, isEmpty);

      // The old sale is all there. Its payment is unknown (null), and it
      // had no discount, size or add-ons.
      final oldSale = (await db.getSale(1))!;
      expect(oldSale.createdAt, DateTime(2026, 11, 30, 8, 15));
      expect(oldSale.total, 18000);
      expect(oldSale.items.single.name, 'Kapeng Barako');
      expect(oldSale.items.single.quantity, 2);
      expect(oldSale.items.single.sizeName, isNull);
      expect(oldSale.items.single.addOns, isEmpty);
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

      // The file now says version 4, so the upgrade won't run again.
      final raw = await openRaw(dbPath);
      expect(await raw.getVersion(), 4);
      await raw.close();
    });

    test('ends with the same table layout as a fresh install', () async {
      await createVersion1Database(dbPath);
      final db = openDb();
      await db.getMenu(); // runs the upgrade
      await db.close();
      final upgraded = await schema(dbPath);

      final freshPath = '${tempDir.path}${Platform.pathSeparator}fresh.db';
      final fresh = DatabaseService(
        factory: databaseFactoryFfi,
        path: freshPath,
      );
      await fresh.getMenu(); // creates the database
      await fresh.close();

      expect(upgraded, await schema(freshPath));
      expect(upgraded, contains('sales.discount_amount INTEGER 1 0 pk0'));
      expect(upgraded, contains('sale_items.size_name TEXT 0 null pk0'));
      expect(upgraded, contains('app_settings.key TEXT 0 null pk1'));
      expect(
        upgraded,
        contains(
          'menu_item_sizes.menu_item_id -> menu_items.id on delete CASCADE',
        ),
      );
    });
  });

  group('upgrade from version 2', () {
    test('turns categories into a list, keeps every item and sale', () async {
      await createVersion2Database(dbPath);
      final db = openDb();

      final menu = await db.getMenu();
      // Categories in the order they first appeared in the menu.
      expect(menu.categories.map((c) => c.name), [
        'Coffee',
        'Pastries',
        'Add-ons',
      ]);
      // Items in their old order, each with its old price as its one size.
      expect(menu.items.map((i) => (i.name, i.sizes.single.price)), [
        ('Kapeng Barako', 9000),
        ('Pandesal', 1000),
        ('Extra Shot', 3000),
        ('Oat Milk', 3500),
      ]);
      expect(menu.items.map((i) => menu.categoryName(i.categoryId)), [
        'Coffee',
        'Pastries',
        'Add-ons',
        'Add-ons',
      ]);

      // Both old sales are still there, with their payment.
      final gcashSale = (await db.getSale(2))!;
      expect(gcashSale.payment!.method, PaymentMethod.gcash);
      expect(gcashSale.payment!.gcashReference, '555');
      expect(gcashSale.items.single.name, 'Oat Milk');
      expect((await db.getSale(1))!.items.single.name, 'Kapeng Barako');

      // New sales continue the numbering.
      expect(
        await db.insertSale(
          Sale(
            createdAt: DateTime(2026, 12, 6),
            subtotal: 0,
            total: 0,
            items: const [],
          ),
        ),
        3,
      );
      await db.close();
    });

    test('ends with the same table layout as a fresh install', () async {
      await createVersion2Database(dbPath);
      final db = openDb();
      await db.getMenu();
      await db.close();

      final freshPath = '${tempDir.path}${Platform.pathSeparator}fresh.db';
      final fresh = DatabaseService(
        factory: databaseFactoryFfi,
        path: freshPath,
      );
      await fresh.getMenu();
      await fresh.close();

      expect(await schema(dbPath), await schema(freshPath));
    });
  });
}
