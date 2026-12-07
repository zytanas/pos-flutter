import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/models/audit_entry.dart';
import 'package:pos_flutter/models/discount.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/models/payment.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/models/sales_history.dart';
import 'package:pos_flutter/models/staff_member.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/sample_menu.dart';
import 'package:pos_flutter/utils/date_range.dart';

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

/// Builds a database exactly as version 4 of the app (phase 6) left it:
/// categories, sizes and add-ons on the menu, an owner PIN, and two paid
/// sales (one cash with a size and an add-on, one GCash with a discount).
///
/// Like the fixtures above, this SQL stands for a real tablet's database
/// and must never change.
Future<void> createVersion4Database(String path) async {
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 4,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        for (final sql in [
          '''CREATE TABLE categories (
            id         TEXT PRIMARY KEY,
            name       TEXT NOT NULL,
            sort_order INTEGER NOT NULL
          )''',
          '''CREATE TABLE menu_items (
            id           TEXT PRIMARY KEY,
            name         TEXT NOT NULL,
            category_id  TEXT NOT NULL REFERENCES categories(id),
            is_available INTEGER NOT NULL DEFAULT 1,
            sort_order   INTEGER NOT NULL
          )''',
          '''CREATE TABLE menu_item_sizes (
            id           INTEGER PRIMARY KEY AUTOINCREMENT,
            menu_item_id TEXT NOT NULL
                         REFERENCES menu_items(id) ON DELETE CASCADE,
            name         TEXT NOT NULL,
            price        INTEGER NOT NULL,
            sort_order   INTEGER NOT NULL
          )''',
          '''CREATE TABLE add_ons (
            id         TEXT PRIMARY KEY,
            name       TEXT NOT NULL,
            price      INTEGER NOT NULL,
            sort_order INTEGER NOT NULL
          )''',
          '''CREATE TABLE menu_item_add_ons (
            menu_item_id TEXT NOT NULL
                         REFERENCES menu_items(id) ON DELETE CASCADE,
            add_on_id    TEXT NOT NULL
                         REFERENCES add_ons(id) ON DELETE CASCADE,
            PRIMARY KEY (menu_item_id, add_on_id)
          )''',
          '''CREATE TABLE sales (
            id                 INTEGER PRIMARY KEY AUTOINCREMENT,
            created_at         INTEGER NOT NULL,
            subtotal           INTEGER NOT NULL,
            total              INTEGER NOT NULL,
            payment_method     TEXT,
            cash_received      INTEGER,
            change_amount      INTEGER,
            discount_type      TEXT,
            discount_amount    INTEGER NOT NULL DEFAULT 0,
            discount_name      TEXT,
            discount_id_number TEXT,
            gcash_reference    TEXT
          )''',
          '''CREATE TABLE sale_items (
            id           INTEGER PRIMARY KEY AUTOINCREMENT,
            sale_id      INTEGER NOT NULL REFERENCES sales(id),
            menu_item_id TEXT NOT NULL,
            name         TEXT NOT NULL,
            unit_price   INTEGER NOT NULL,
            quantity     INTEGER NOT NULL,
            line_total   INTEGER NOT NULL,
            size_name    TEXT
          )''',
          '''CREATE TABLE sale_item_add_ons (
            id           INTEGER PRIMARY KEY AUTOINCREMENT,
            sale_item_id INTEGER NOT NULL REFERENCES sale_items(id),
            name         TEXT NOT NULL,
            price        INTEGER NOT NULL
          )''',
          'CREATE INDEX idx_sale_items_sale_id ON sale_items(sale_id)',
          'CREATE INDEX idx_sales_created_at ON sales(created_at)',
          'CREATE INDEX idx_menu_item_sizes_item '
              'ON menu_item_sizes(menu_item_id)',
          'CREATE INDEX idx_sale_item_add_ons_item '
              'ON sale_item_add_ons(sale_item_id)',
          '''CREATE TABLE app_settings (
            key   TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )''',
        ]) {
          await db.execute(sql);
        }
      },
    ),
  );

  await db.insert('categories', {
    'id': 'cat-1',
    'name': 'Milk Tea',
    'sort_order': 0,
  });
  await db.insert('menu_items', {
    'id': 'item-wintermelon',
    'name': 'Wintermelon',
    'category_id': 'cat-1',
    'is_available': 0, // sold out
    'sort_order': 0,
  });
  await db.insert('menu_item_sizes', {
    'menu_item_id': 'item-wintermelon',
    'name': 'Medio',
    'price': 9000,
    'sort_order': 0,
  });
  await db.insert('menu_item_sizes', {
    'menu_item_id': 'item-wintermelon',
    'name': 'Grande',
    'price': 11000,
    'sort_order': 1,
  });
  await db.insert('add_ons', {
    'id': 'addon-pearls',
    'name': 'Pearls',
    'price': 1500,
    'sort_order': 0,
  });
  await db.insert('menu_item_add_ons', {
    'menu_item_id': 'item-wintermelon',
    'add_on_id': 'addon-pearls',
  });
  await db.insert('app_settings', {
    'key': 'owner_pin_hash',
    'value': 'pbkdf2-sha256\$stored-hash',
  });

  // Sale 1: cash, 2 × Wintermelon Grande + Pearls.
  await db.insert('sales', {
    'id': 1,
    'created_at': DateTime(2026, 12, 5, 14, 30).millisecondsSinceEpoch,
    'subtotal': 25000,
    'total': 25000,
    'payment_method': 'cash',
    'cash_received': 30000,
    'change_amount': 5000,
  });
  final lineId = await db.insert('sale_items', {
    'sale_id': 1,
    'menu_item_id': 'item-wintermelon',
    'name': 'Wintermelon',
    'size_name': 'Grande',
    'unit_price': 12500,
    'quantity': 2,
    'line_total': 25000,
  });
  await db.insert('sale_item_add_ons', {
    'sale_item_id': lineId,
    'name': 'Pearls',
    'price': 1500,
  });

  // Sale 2: GCash with a Senior discount.
  await db.insert('sales', {
    'id': 2,
    'created_at': DateTime(2026, 12, 6, 10).millisecondsSinceEpoch,
    'subtotal': 9000,
    'total': 7200,
    'payment_method': 'gcash',
    'change_amount': 0,
    'gcash_reference': '9876',
    'discount_type': 'senior_citizen',
    'discount_amount': 1800,
    'discount_name': 'Lola Remedios',
    'discount_id_number': 'SC-0042',
  });
  await db.insert('sale_items', {
    'sale_id': 2,
    'menu_item_id': 'item-wintermelon',
    'name': 'Wintermelon',
    'size_name': 'Medio',
    'unit_price': 9000,
    'quantity': 1,
    'line_total': 9000,
  });
  await db.close();
}

/// Builds a database exactly as version 5 of the app (phase 8) left it: the
/// version 4 database above, upgraded with the phase 8 SQL, with sale 1
/// voided and one activity log entry.
///
/// Like the other builders, the SQL is copied on purpose and must never
/// change: it stands for the database already on a customer's tablet.
Future<void> createVersion5Database(String path) async {
  await createVersion4Database(path);
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 5,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onUpgrade: (db, oldVersion, newVersion) async {
        for (final sql in [
          "ALTER TABLE sales ADD COLUMN status TEXT NOT NULL DEFAULT 'paid'",
          '''CREATE TABLE sale_reversals (
            id         INTEGER PRIMARY KEY AUTOINCREMENT,
            sale_id    INTEGER NOT NULL UNIQUE REFERENCES sales(id),
            type       TEXT NOT NULL,
            reason     TEXT NOT NULL,
            note       TEXT,
            amount     INTEGER NOT NULL,
            actor      TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )''',
          '''CREATE TABLE audit_log (
            id         INTEGER PRIMARY KEY AUTOINCREMENT,
            created_at INTEGER NOT NULL,
            actor      TEXT NOT NULL,
            action     TEXT NOT NULL,
            details    TEXT NOT NULL,
            related_id TEXT
          )''',
          'CREATE INDEX idx_sales_status ON sales(status)',
          'CREATE INDEX idx_audit_log_created_at ON audit_log(created_at)',
        ]) {
          await db.execute(sql);
        }
      },
    ),
  );

  final voidedAt = DateTime(2026, 12, 5, 15).millisecondsSinceEpoch;
  await db.update('sales', {'status': 'voided'}, where: 'id = 1');
  await db.insert('sale_reversals', {
    'sale_id': 1,
    'type': 'void',
    'reason': 'wrong_item',
    'amount': 25000,
    'actor': 'owner',
    'created_at': voidedAt,
  });
  await db.insert('audit_log', {
    'created_at': voidedAt,
    'actor': 'owner',
    'action': 'sale_voided',
    'details': 'Order #0001 · ₱250.00',
    'related_id': '1',
  });
  await db.close();
}

/// Version 5 plus version 6's one change (discount_vat_exempt on sales),
/// as phase 9 step 2 left a tablet. Sale 3 has a VAT-exempt discount.
/// Never change it: it stands for databases already out there.
Future<void> createVersion6Database(String path) async {
  await createVersion5Database(path);
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 6,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onUpgrade: (db, oldVersion, newVersion) => db.execute(
        'ALTER TABLE sales ADD COLUMN '
        'discount_vat_exempt INTEGER NOT NULL DEFAULT 0',
      ),
    ),
  );
  await db.insert('sales', {
    'id': 3,
    'created_at': DateTime(2026, 12, 6, 10).millisecondsSinceEpoch,
    'subtotal': 10000,
    'total': 7143,
    'payment_method': 'cash',
    'cash_received': 10000,
    'change_amount': 2857,
    'discount_type': 'senior_citizen',
    'discount_amount': 2857,
    'discount_vat_exempt': 1071,
    'discount_name': 'Lola Remedios',
    'discount_id_number': 'SC-1',
  });
  await db.insert('audit_log', {
    'created_at': DateTime(2026, 12, 6, 11).millisecondsSinceEpoch,
    'actor': 'owner',
    'action': 'settings_changed',
    'details': 'VAT-registered: off → on',
  });
  await db.close();
}

/// The owner's PIN hash, read through the staff table (version 7+).
Future<String?> ownerPinHash(DatabaseService db) async {
  final owner = (await db.getStaff()).where((m) => m.isOwner).single;
  return db.getStaffPinHash(owner.id);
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

      // The file now has the latest version, so the upgrade won't run again.
      final raw = await openRaw(dbPath);
      expect(await raw.getVersion(), DatabaseService.version);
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

  group('upgrade from version 4', () {
    test(
      'keeps every sale, the menu and the PIN; old sales are paid',
      () async {
        await createVersion4Database(dbPath);
        final db = openDb();

        // Both sales are all there, and count as paid.
        final cashSale = (await db.getSale(1))!;
        expect(cashSale.status, SaleStatus.paid);
        expect(cashSale.reversal, isNull);
        expect(cashSale.total, 25000);
        expect(cashSale.payment!.cashReceived, 30000);
        expect(cashSale.items.single.sizeName, 'Grande');
        expect(cashSale.items.single.addOns.single.name, 'Pearls');

        final gcashSale = (await db.getSale(2))!;
        expect(gcashSale.status, SaleStatus.paid);
        expect(gcashSale.total, 7200);
        expect(gcashSale.discount!.customerName, 'Lola Remedios');
        expect(gcashSale.payment!.gcashReference, '9876');

        // The menu and the owner PIN are untouched.
        final menu = await db.getMenu();
        final wintermelon = menu.items.single;
        expect(wintermelon.isAvailable, isFalse);
        expect(wintermelon.sizes.map((s) => (s.name, s.price)), [
          ('Medio', 9000),
          ('Grande', 11000),
        ]);
        expect(menu.addOnsFor(wintermelon).single.name, 'Pearls');
        // The owner PIN made it all the way (it's in the staff table now).
        expect(await ownerPinHash(db), 'pbkdf2-sha256\$stored-hash');

        // The activity log starts empty.
        expect(
          await db.getAuditLog(from: DateTime(2000), to: DateTime(2100)),
          isEmpty,
        );

        // Old sales can be refunded, and new sales continue the numbering.
        final refund = await db.reverseSale(
          saleId: 2,
          type: ReversalType.refund,
          reason: ReversalReason.paymentIssue,
        );
        expect(refund.amount, 7200);
        expect((await db.getSale(2))!.status, SaleStatus.refunded);
        expect(
          await db.insertSale(
            Sale(
              createdAt: DateTime(2026, 12, 7),
              subtotal: 0,
              total: 0,
              items: const [],
            ),
          ),
          3,
        );
        await db.close();

        final raw = await openRaw(dbPath);
        expect(await raw.getVersion(), DatabaseService.version);
        await raw.close();
      },
    );

    test('ends with the same table layout as a fresh install', () async {
      await createVersion4Database(dbPath);
      final db = openDb();
      await db.getMenu();
      await db.close();
      final upgraded = await schema(dbPath);

      final freshPath = '${tempDir.path}${Platform.pathSeparator}fresh.db';
      final fresh = DatabaseService(
        factory: databaseFactoryFfi,
        path: freshPath,
      );
      await fresh.getMenu();
      await fresh.close();

      expect(upgraded, await schema(freshPath));
      expect(upgraded, contains("sales.status TEXT 1 'paid' pk0"));
      expect(upgraded, contains('index idx_sales_status on sales'));
      expect(upgraded, contains('index idx_sales_created_at on sales'));
      expect(upgraded, contains('index idx_audit_log_created_at on audit_log'));
      expect(
        upgraded,
        contains('sale_reversals.sale_id -> sales.id on delete NO ACTION'),
      );
    });
  });

  group('upgrade from version 5', () {
    test('keeps sales, voids, the log and the PIN; old discounts have no '
        'VAT part', () async {
      await createVersion5Database(dbPath);
      final db = openDb();

      // The voided sale is still voided, with its void record.
      final voided = (await db.getSale(1))!;
      expect(voided.status, SaleStatus.voided);
      expect(voided.reversal!.reason, ReversalReason.wrongItem);
      expect(voided.items.single.addOns.single.name, 'Pearls');

      // The old flat-20% discount is unchanged and has no VAT part.
      final discounted = (await db.getSale(2))!;
      expect(discounted.status, SaleStatus.paid);
      expect(discounted.discount!.amount, 1800);
      expect(discounted.discount!.vatExempt, 0);
      expect(discounted.discount!.percentAmount, 1800);
      expect(discounted.total, 7200);

      // The activity log and owner PIN are kept.
      final log = await db.getAuditLog(
        from: DateTime(2000),
        to: DateTime(2100),
      );
      expect(log.single.action, AuditAction.saleVoided);
      expect(await ownerPinHash(db), 'pbkdf2-sha256\$stored-hash');

      // A new VAT-exempt discount is saved with its VAT part, and the
      // numbering continues.
      final newId = await db.insertSale(
        Sale(
          createdAt: DateTime(2026, 12, 7, 9),
          subtotal: 10000,
          total: 7143,
          items: const [
            SaleItem(
              menuItemId: 'item-wintermelon',
              name: 'Wintermelon',
              unitPrice: 10000,
              quantity: 1,
            ),
          ],
          payment: const Payment.cash(cashReceived: 10000, changeAmount: 2857),
          discount: const Discount(
            type: DiscountType.pwd,
            amount: 2857,
            vatExempt: 1071,
            customerName: 'Juan Dela Cruz',
            idNumber: 'PWD-77',
          ),
        ),
      );
      expect(newId, 3);
      final saved = (await db.getSale(3))!.discount!;
      expect(saved.vatExempt, 1071);
      expect(saved.percentAmount, 1786);
      await db.close();

      final raw = await openRaw(dbPath);
      expect(await raw.getVersion(), DatabaseService.version);
      await raw.close();
    });

    test('ends with the same table layout as a fresh install', () async {
      await createVersion5Database(dbPath);
      final db = openDb();
      await db.getMenu();
      await db.close();
      final upgraded = await schema(dbPath);

      final freshPath = '${tempDir.path}${Platform.pathSeparator}fresh.db';
      final fresh = DatabaseService(
        factory: databaseFactoryFfi,
        path: freshPath,
      );
      await fresh.getMenu();
      await fresh.close();

      expect(upgraded, await schema(freshPath));
      expect(upgraded, contains('sales.discount_vat_exempt INTEGER 1 0 pk0'));
    });
  });

  group('upgrade from version 6', () {
    test('the owner PIN becomes an owner profile; old rows have no '
        'cashier', () async {
      await createVersion6Database(dbPath);
      final db = openDb();

      // One owner, named "Owner", with the same PIN hash, so the PIN the
      // owner knows keeps working. No recovery code yet.
      final staff = await db.getStaff();
      expect(staff, hasLength(1));
      expect(staff.single.name, 'Owner');
      expect(staff.single.role, StaffRole.owner);
      expect(staff.single.isActive, isTrue);
      expect(await ownerPinHash(db), 'pbkdf2-sha256\$stored-hash');
      expect(await db.getRecoveryHash(), isNull);
      // Moved, not copied.
      expect(await db.getSetting('owner_pin_hash'), isNull);

      // Old sales, the void and the log are kept, without a cashier.
      for (final id in [1, 2, 3]) {
        expect((await db.getSale(id))!.cashierName, isNull);
      }
      final voided = (await db.getSale(1))!;
      expect(voided.status, SaleStatus.voided);
      expect(voided.reversal!.cashierName, isNull);
      expect((await db.getSale(3))!.discount!.vatExempt, 1071);
      final log = await db.getAuditLog(
        from: DateTime(2000),
        to: DateTime(2100),
      );
      expect(log.map((e) => e.action), [
        AuditAction.settingsChanged,
        AuditAction.saleVoided,
      ]);
      expect(log.every((e) => e.cashierName == null), isTrue);

      // New rows get whoever is signed in.
      db.signedInStaffId = staff.single.id;
      final newId = await db.insertSale(
        Sale(
          createdAt: DateTime(2026, 12, 7, 9),
          subtotal: 9000,
          total: 9000,
          items: const [
            SaleItem(
              menuItemId: 'item-wintermelon',
              name: 'Wintermelon',
              unitPrice: 9000,
              quantity: 1,
            ),
          ],
        ),
      );
      expect(newId, 4);
      expect((await db.getSale(4))!.cashierName, 'Owner');
      await db.close();

      final raw = await openRaw(dbPath);
      expect(await raw.getVersion(), DatabaseService.version);
      await raw.close();
    });

    test('a tablet that never set an owner PIN gets no owner', () async {
      await createVersion6Database(dbPath);
      final raw = await databaseFactoryFfi.openDatabase(dbPath);
      await raw.delete('app_settings', where: "key = 'owner_pin_hash'");
      await raw.close();

      final db = openDb();
      expect(await db.getStaff(), isEmpty);
      await db.close();
    });

    test('ends with the same table layout as a fresh install', () async {
      await createVersion6Database(dbPath);
      final db = openDb();
      await db.getMenu();
      await db.close();
      final upgraded = await schema(dbPath);

      final freshPath = '${tempDir.path}${Platform.pathSeparator}fresh.db';
      final fresh = DatabaseService(
        factory: databaseFactoryFfi,
        path: freshPath,
      );
      await fresh.getMenu();
      await fresh.close();

      expect(upgraded, await schema(freshPath));
      for (final table in ['sales', 'sale_reversals', 'audit_log']) {
        expect(
          upgraded,
          contains('$table.cashier_id -> staff.id on delete NO ACTION'),
        );
      }
      expect(upgraded, contains('index idx_staff_one_owner on staff'));
    });

    test('the database refuses a second owner', () async {
      final db = openDb();
      await db.insertStaff(
        name: 'Maria',
        role: StaffRole.owner,
        pinHash: 'hash-1',
        action: AuditAction.ownerPinSet,
      );
      await expectLater(
        db.insertStaff(
          name: 'Someone',
          role: StaffRole.owner,
          pinHash: 'hash-2',
          action: AuditAction.ownerPinSet,
        ),
        throwsA(isA<DatabaseException>()),
      );
      // Cashiers are fine.
      await db.insertStaff(
        name: 'Ana',
        role: StaffRole.cashier,
        pinHash: 'hash-3',
        action: AuditAction.staffAdded,
      );
      expect((await db.getStaff()).map((m) => m.name), ['Maria', 'Ana']);
      await db.close();
    });
  });

  group('voids and refunds', () {
    final now = DateTime(2026, 12, 7, 15, 30);

    DatabaseService openDbAt() => DatabaseService(
      factory: databaseFactoryFfi,
      path: dbPath,
      clock: () => now,
    );

    /// A paid cash sale of one ₱150.00 latte.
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

    test('a void is its own record; the sale is kept, only its status '
        'changes', () async {
      final db = openDbAt();
      final id = await db.insertSale(latteSale());

      final reversal = await db.reverseSale(
        saleId: id,
        type: ReversalType.voidSale,
        reason: ReversalReason.wrongItem,
      );
      expect(reversal.amount, 15000);
      expect(reversal.actor, AuditActor.owner);
      expect(reversal.createdAt, now);
      expect(reversal.reasonText, 'Wrong item');
      await db.close();

      // After a restart: the sale is still there, unchanged, marked void,
      // and carries who/when/why.
      final again = openDbAt();
      final sale = (await again.getSale(id))!;
      expect(sale.status, SaleStatus.voided);
      expect(sale.total, 15000);
      expect(sale.items.single.name, 'Latte');
      expect(sale.payment!.cashReceived, 20000);
      expect(sale.reversal!.type, ReversalType.voidSale);
      expect(sale.reversal!.reason, ReversalReason.wrongItem);
      expect(sale.reversal!.createdAt, now);
      expect(sale.reversal!.amount, 15000);
      await again.close();
    });

    test('a sale can be voided or refunded only once', () async {
      final db = openDbAt();
      final id = await db.insertSale(latteSale());
      await db.reverseSale(
        saleId: id,
        type: ReversalType.refund,
        reason: ReversalReason.customerChangedMind,
      );

      // A second refund, or a void after the refund, is refused.
      for (final type in ReversalType.values) {
        await expectLater(
          db.reverseSale(
            saleId: id,
            type: type,
            reason: ReversalReason.duplicateOrder,
          ),
          throwsStateError,
        );
      }

      // Still the first refund, and only one log entry for it.
      final sale = (await db.getSale(id))!;
      expect(sale.status, SaleStatus.refunded);
      expect(sale.reversal!.reason, ReversalReason.customerChangedMind);
      final log = await db.getAuditLog(
        from: DateTime(2000),
        to: DateTime(2100),
      );
      expect(log.map((e) => e.action), [AuditAction.saleRefunded]);
      await db.close();
    });

    test('"Other" needs a note; an unknown sale is refused; nothing is '
        'saved', () async {
      final db = openDbAt();
      final id = await db.insertSale(latteSale());

      await expectLater(
        db.reverseSale(
          saleId: id,
          type: ReversalType.voidSale,
          reason: ReversalReason.other,
          note: '   ',
        ),
        throwsArgumentError,
      );
      await expectLater(
        db.reverseSale(
          saleId: 999,
          type: ReversalType.voidSale,
          reason: ReversalReason.wrongItem,
        ),
        throwsStateError,
      );

      expect((await db.getSale(id))!.status, SaleStatus.paid);
      expect(
        await db.getAuditLog(from: DateTime(2000), to: DateTime(2100)),
        isEmpty,
      );
      await db.close();
    });

    test(
      'the activity log records the refund with amount and reason',
      () async {
        final db = openDbAt();
        final id = await db.insertSale(latteSale());
        await db.reverseSale(
          saleId: id,
          type: ReversalType.refund,
          reason: ReversalReason.other,
          note: '  Customer is allergic to oat milk ',
        );

        final sale = (await db.getSale(id))!;
        expect(sale.reversal!.note, 'Customer is allergic to oat milk');
        expect(
          sale.reversal!.reasonText,
          'Other: Customer is allergic to oat milk',
        );

        final entry = (await db.getAuditLog(
          from: DateTime(2000),
          to: DateTime(2100),
        )).single;
        expect(entry.action, AuditAction.saleRefunded);
        expect(entry.actor, AuditActor.owner);
        expect(entry.createdAt, now);
        expect(entry.relatedId, '$id');
        expect(
          entry.details,
          'Order #$id, ₱150.00: Other: Customer is allergic to oat milk',
        );
        await db.close();
      },
    );
  });

  group('activity log', () {
    Future<List<(AuditAction, String)>> allEntries(DatabaseService db) async {
      final log = await db.getAuditLog(
        from: DateTime(2000),
        to: DateTime(2100),
      );
      // Oldest first is easier to read in a test.
      return [for (final e in log.reversed) (e.action, e.details)];
    }

    test(
      'menu changes are logged by the owner, with readable details',
      () async {
        final db = openDb();
        final menu = await db.getMenu();
        // Seeding the sample menu is not a change by anyone.
        expect(await allEntries(db), isEmpty);

        final ube = await db.addMenuItem(
          const MenuItem(
            id: '',
            name: 'Ube Latte',
            categoryId: 'coffee',
            sizes: [MenuSize(name: 'Regular', price: 15000)],
          ),
        );
        // Only the price: a "Price changed" entry, no "Item edited".
        await db.updateMenuItem(
          ube.copyWith(sizes: const [MenuSize(name: 'Regular', price: 16000)]),
        );
        // Only the name: an "Item edited" entry, no "Price changed".
        final renamed = ube.copyWith(
          name: 'Iced Ube Latte',
          sizes: const [MenuSize(name: 'Regular', price: 16000)],
        );
        await db.updateMenuItem(renamed);
        // Saving without changes writes nothing.
        await db.updateMenuItem(renamed);
        await db.setItemAvailable(ube.id, isAvailable: false);
        await db.setItemAvailable(ube.id, isAvailable: true);
        await db.deleteMenuItem(ube.id);

        final frappe = await db.addCategory('Frappe');
        await db.renameCategory(frappe.id, 'Frappés');
        await db.deleteCategory(frappe.id);
        await db.reorderCategories(
          [for (final c in menu.categories) c.id].reversed.toList(),
        );

        final oat = menu.addOns.firstWhere((a) => a.name == 'Oat milk');
        await db.updateAddOn(AddOn(id: oat.id, name: 'Oat milk', price: 4000));

        expect(await allEntries(db), [
          (AuditAction.itemAdded, 'Ube Latte: Regular ₱150.00'),
          (AuditAction.priceChanged, 'Ube Latte: Regular ₱150.00 → ₱160.00'),
          (AuditAction.itemEdited, 'Iced Ube Latte: renamed from "Ube Latte"'),
          (AuditAction.itemSoldOut, 'Iced Ube Latte'),
          (AuditAction.itemAvailable, 'Iced Ube Latte'),
          (AuditAction.itemDeleted, 'Iced Ube Latte: Regular ₱160.00'),
          (AuditAction.categoryAdded, 'Frappe'),
          (AuditAction.categoryRenamed, '"Frappe" → "Frappés"'),
          (AuditAction.categoryDeleted, 'Frappés'),
          (AuditAction.categoriesReordered, ''),
          (AuditAction.priceChanged, 'Oat milk (add-on): ₱35.00 → ₱40.00'),
        ]);

        final log = await db.getAuditLog(
          from: DateTime(2000),
          to: DateTime(2100),
        );
        expect(log.every((e) => e.actor == AuditActor.owner), isTrue);
        expect(log.last.relatedId, ube.id); // the oldest: item added
        await db.close();
      },
    );

    test('a refused change writes no log entry', () async {
      final db = openDb();
      await db.getMenu();

      // Coffee still has items, so it can't be deleted.
      await expectLater(db.deleteCategory('coffee'), throwsStateError);
      // An item needs at least one size.
      final menu = await db.getMenu();
      await expectLater(
        db.updateMenuItem(menu.items.first.copyWith(sizes: const [])),
        throwsArgumentError,
      );

      expect(await allEntries(db), isEmpty);
      await db.close();
    });

    test('filters by date, newest first, a page at a time', () async {
      var now = DateTime(2026, 12, 6, 23, 59);
      final db = DatabaseService(
        factory: databaseFactoryFfi,
        path: dbPath,
        clock: () => now,
      );
      Future<void> logAt(DateTime time, String details) {
        now = time;
        return db.addAuditEntry(
          AuditAction.ownerUnlocked,
          actor: AuditActor.owner,
          details: details,
        );
      }

      await logAt(DateTime(2026, 12, 6, 23, 59), 'yesterday');
      await logAt(DateTime(2026, 12, 7, 8), 'morning');
      await logAt(DateTime(2026, 12, 7, 17), 'afternoon');
      await logAt(DateTime(2026, 12, 8), 'tomorrow');

      final dec7 = DateTime(2026, 12, 7);
      final dec8 = DateTime(2026, 12, 8);
      final today = await db.getAuditLog(from: dec7, to: dec8);
      expect(today.map((e) => e.details), ['afternoon', 'morning']);
      expect(today.first.createdAt, DateTime(2026, 12, 7, 17));

      final secondPage = await db.getAuditLog(
        from: dec7,
        to: dec8,
        limit: 1,
        offset: 1,
      );
      expect(secondPage.map((e) => e.details), ['morning']);
      await db.close();
    });
  });

  group('sales history', () {
    final today = DateRange.day(DateTime(2026, 12, 7));
    final yesterday = DateRange.day(DateTime(2026, 12, 6));

    /// Saves a sale of [total] centavos at [at] and returns its number.
    /// [quantities] are the line quantities (2 + 1 = 3 items).
    Future<int> addSale(
      DatabaseService db,
      DateTime at,
      int total, {
      PaymentMethod method = PaymentMethod.cash,
      String? seniorName,
      List<int> quantities = const [1],
    }) {
      return db.insertSale(
        Sale(
          createdAt: at,
          subtotal: total,
          total: total,
          items: [
            for (final quantity in quantities)
              SaleItem(
                menuItemId: 'x',
                name: 'Latte',
                unitPrice: 0,
                quantity: quantity,
              ),
          ],
          payment: method == PaymentMethod.cash
              ? Payment.cash(cashReceived: total, changeAmount: 0)
              : const Payment.gcash(),
          discount: seniorName == null
              ? null
              : Discount(
                  type: DiscountType.seniorCitizen,
                  amount: 0,
                  customerName: seniorName,
                  idNumber: 'SC-1',
                ),
        ),
      );
    }

    test(
      'rows: newest first, with item count, payment, discount, status',
      () async {
        final db = openDb();
        final first = await addSale(
          db,
          DateTime(2026, 12, 7, 9),
          50000,
          seniorName: 'Juan dela Cruz',
          quantities: [2, 1, 1],
        );
        final second = await addSale(
          db,
          DateTime(2026, 12, 7, 10),
          14000,
          method: PaymentMethod.gcash,
        );
        await db.reverseSale(
          saleId: second,
          type: ReversalType.voidSale,
          reason: ReversalReason.wrongItem,
        );
        await addSale(db, DateTime(2026, 12, 6, 23, 59), 9900); // yesterday

        final rows = await db.getSalesPage(SalesFilter(range: today));
        expect(rows.map((r) => r.id), [second, first]);
        expect(rows[0].status, SaleStatus.voided);
        expect(rows[0].paymentMethod, PaymentMethod.gcash);
        expect(rows[0].discountType, isNull);
        expect(rows[1].itemCount, 4);
        expect(rows[1].total, 50000);
        expect(rows[1].discountType, DiscountType.seniorCitizen);
        expect(rows[1].createdAt, DateTime(2026, 12, 7, 9));

        final yesterdayRows = await db.getSalesPage(
          SalesFilter(range: yesterday),
        );
        expect(yesterdayRows.single.total, 9900);
        await db.close();
      },
    );

    test(
      'totals leave out voided and refunded sales, but count them',
      () async {
        final db = openDb();
        await addSale(db, DateTime(2026, 12, 7, 9), 50000);
        await addSale(db, DateTime(2026, 12, 7, 9, 30), 30000);
        final voided = await addSale(db, DateTime(2026, 12, 7, 10), 14000);
        final refunded = await addSale(db, DateTime(2026, 12, 7, 11), 22500);
        await addSale(db, DateTime(2026, 12, 6, 12), 99900); // yesterday
        await db.reverseSale(
          saleId: voided,
          type: ReversalType.voidSale,
          reason: ReversalReason.duplicateOrder,
        );
        await db.reverseSale(
          saleId: refunded,
          type: ReversalType.refund,
          reason: ReversalReason.customerChangedMind,
        );

        final summary = await db.getSalesSummary(SalesFilter(range: today));
        expect(summary.paidCount, 2);
        expect(summary.paidTotal, 80000); // ₱500 + ₱300, not the ₱140/₱225
        expect(summary.voidedCount, 1);
        expect(summary.refundedCount, 1);

        // Both still show in the list.
        expect(await db.getSalesPage(SalesFilter(range: today)), hasLength(4));

        // A day without sales.
        final empty = await db.getSalesSummary(
          SalesFilter(range: DateRange.day(DateTime(2026, 12, 1))),
        );
        expect(empty.paidCount, 0);
        expect(empty.paidTotal, 0);
        await db.close();
      },
    );

    test(
      'payment filter and search (order number or Senior/PWD name)',
      () async {
        final db = openDb();
        final juan = await addSale(
          db,
          DateTime(2026, 12, 7, 9),
          40000,
          seniorName: 'Juan dela Cruz',
        );
        final gcash = await addSale(
          db,
          DateTime(2026, 12, 7, 10),
          20000,
          method: PaymentMethod.gcash,
          seniorName: 'Maria Santos',
        );
        final plain = await addSale(db, DateTime(2026, 12, 7, 11), 10000);

        Future<List<int>> ids({
          PaymentMethod? method,
          String search = '',
        }) async {
          final rows = await db.getSalesPage(
            SalesFilter(range: today, paymentMethod: method, search: search),
          );
          return rows.map((r) => r.id).toList();
        }

        expect(await ids(method: PaymentMethod.cash), [plain, juan]);
        expect(await ids(method: PaymentMethod.gcash), [gcash]);

        // Order number, typed any way.
        expect(await ids(search: '$plain'), [plain]);
        expect(await ids(search: '#000$plain'), [plain]);
        // Part of a name, any case.
        expect(await ids(search: 'juan'), [juan]);
        expect(await ids(search: 'SANTOS'), [gcash]);
        expect(await ids(search: 'nobody'), isEmpty);
        // `%` and `_` are plain characters, not wildcards.
        expect(await ids(search: '%'), isEmpty);
        expect(await ids(search: '_'), isEmpty);
        // Search and payment filter together.
        expect(await ids(method: PaymentMethod.cash, search: 'maria'), isEmpty);

        // The summary follows the same filters.
        final summary = await db.getSalesSummary(
          SalesFilter(range: today, search: 'juan'),
        );
        expect(summary.paidCount, 1);
        expect(summary.paidTotal, 40000);
        await db.close();
      },
    );

    test('pages continue without gaps or repeats', () async {
      final db = openDb();
      for (var i = 0; i < 7; i++) {
        await addSale(db, DateTime(2026, 12, 7, 8, i), 100 * (i + 1));
      }
      final filter = SalesFilter(range: today);
      final page1 = await db.getSalesPage(filter, limit: 3);
      final page2 = await db.getSalesPage(filter, limit: 3, offset: 3);
      final page3 = await db.getSalesPage(filter, limit: 3, offset: 6);
      expect(page1.map((r) => r.id), [7, 6, 5]);
      expect(page2.map((r) => r.id), [4, 3, 2]);
      expect(page3.map((r) => r.id), [1]);
      await db.close();
    });

    test(
      'saving, voiding and refunding tell Sales history to reload',
      () async {
        final db = openDb();
        var changes = 0;
        db.salesRevision.addListener(() => changes++);
        final id = await addSale(db, DateTime(2026, 12, 7, 9), 10000);
        expect(changes, 1);
        await db.reverseSale(
          saleId: id,
          type: ReversalType.refund,
          reason: ReversalReason.paymentIssue,
        );
        expect(changes, 2);
        await db.close();
      },
    );
  });
}
