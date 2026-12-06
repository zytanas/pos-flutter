import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/models/menu.dart';
import 'package:pos_flutter/models/menu_category.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/services/sample_menu.dart';

/// Everything that reads or writes the local SQLite database goes through
/// this class, so the screens never need to write SQL themselves.
///
/// HOW IT WORKS (short version)
/// - SQLite is a small database stored as a single file on the tablet
///   (here `pos.db`). It works fully offline.
/// - The file is created the first time the app runs. At that moment
///   `_onCreate` builds the tables and copies in the sample menu ("seeding").
///   On every later launch the existing file is just opened.
/// - The database has a version number (`_version`). When a later phase
///   needs a new column or table, we bump the number and add an
///   `onUpgrade` step that changes existing databases without losing sales.
///
/// Dart note: `import ... as p` gives a package a short prefix, so its
/// functions are called as `p.join(...)`. It's like
/// `import * as p from 'path'` in JS.
class DatabaseService {
  /// Normally you call `DatabaseService()` with no arguments.
  ///
  /// The two optional arguments exist for automated tests: they let a test
  /// use a throwaway database on the PC instead of the real one on the
  /// tablet.
  ///
  /// Dart note: the part after the `:` is an "initializer list". It sets
  /// fields before the object is ready. `a ?? b` means "a, or b if a is
  /// null", the same as in JS.
  DatabaseService({DatabaseFactory? factory, String? path})
    : _factory = factory ?? databaseFactory,
      _customPath = path;

  static const String _fileName = 'pos.db';

  /// Bump this when the table layout changes (see the class comment).
  ///
  /// History:
  ///   1  phase 2: menu_items, sales, sale_items
  ///   2  phase 3: payment and Senior/PWD discount columns on sales
  ///   3  phase 6: categories, sizes, add-ons and sold out on the menu;
  ///               size and add-ons on sold items
  ///   4  phase 6: app_settings (the owner PIN)
  static const int _version = 4;

  final DatabaseFactory _factory;
  final String? _customPath;

  /// The open database, created the first time someone asks for it.
  ///
  /// We store the *Future* (like a JS Promise), not the Database itself.
  /// If two parts of the app ask for the database at the same moment,
  /// both wait for the same open call instead of opening the file twice.
  Future<Database>? _database;

  /// Goes up by one every time the menu is changed (an item marked sold
  /// out, items reordered, ...). Screens that show the menu listen to it and
  /// reload, so the order screen shows changes made in Menu management.
  ///
  /// Flutter note: a ValueNotifier holds one value and tells its listeners
  /// whenever it changes, like a Vue `ref` you can `watch`. Here the value
  /// itself doesn't matter, only that it changed.
  final ValueNotifier<int> menuRevision = ValueNotifier(0);

  void _menuChanged() => menuRevision.value++;

  /// Dart note: `??=` means "if this is null, set it to the right side".
  /// So the first call opens the database and later calls reuse it.
  Future<Database> get _db => _database ??= _open();

  Future<Database> _open() async {
    // getDatabasesPath() is the app's private folder for database files.
    // p.join adds the right "/" between folder and file name.
    final path =
        _customPath ?? p.join(await _factory.getDatabasesPath(), _fileName);

    return _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _version,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  /// Runs every time the database is opened, before anything else.
  Future<void> _onConfigure(Database db) async {
    // SQLite doesn't check `REFERENCES` links between tables unless this is
    // turned on. With it on, SQLite refuses a sale item whose sale_id
    // doesn't point to a real sale.
    await db.execute('PRAGMA foreign_keys = ON');
  }

  // ---------- Table layouts ----------
  //
  // SQLite types used here:
  //   TEXT     a string
  //   INTEGER  a whole number (all money is whole centavos)
  // `NOT NULL` makes SQLite reject a row that leaves the column empty.
  // `PRIMARY KEY` is the unique id of each row.
  // `REFERENCES x(id)` links a row to a row in table x; SQLite refuses a
  // link to a row that doesn't exist. `ON DELETE CASCADE` deletes the linked
  // rows along with it (deleting an item deletes its sizes).
  //
  // The menu tables are written once here and used by both `_onCreate`
  // (new installs) and `_onUpgrade` (existing installs), so the two can't
  // drift apart. A test checks that both end up identical.

  /// Menu categories ("Coffee"), in tab order.
  static const String _createCategories = '''
    CREATE TABLE categories (
      id         TEXT PRIMARY KEY,
      name       TEXT NOT NULL,
      sort_order INTEGER NOT NULL
    )
  ''';

  /// Menu items. Prices live in menu_item_sizes, because each size has its
  /// own price. Deleting a category that still has items is refused (no
  /// CASCADE), so items are never deleted by accident.
  static const String _createMenuItems = '''
    CREATE TABLE menu_items (
      id           TEXT PRIMARY KEY,
      name         TEXT NOT NULL,
      category_id  TEXT NOT NULL REFERENCES categories(id),
      is_available INTEGER NOT NULL DEFAULT 1,  -- 1 = available, 0 = sold out
      sort_order   INTEGER NOT NULL             -- position in the menu grid
    )
  ''';

  /// The sizes of each item and their prices.
  static const String _createMenuItemSizes = '''
    CREATE TABLE menu_item_sizes (
      id           INTEGER PRIMARY KEY AUTOINCREMENT,
      menu_item_id TEXT NOT NULL REFERENCES menu_items(id) ON DELETE CASCADE,
      name         TEXT NOT NULL,     -- '' when the item has only one size
      price        INTEGER NOT NULL,  -- centavos: 14000 = ₱140.00
      sort_order   INTEGER NOT NULL
    )
  ''';

  /// The shop's shared add-on list ("Oat milk", ₱35).
  static const String _createAddOns = '''
    CREATE TABLE add_ons (
      id         TEXT PRIMARY KEY,
      name       TEXT NOT NULL,
      price      INTEGER NOT NULL,  -- centavos, may be 0
      sort_order INTEGER NOT NULL
    )
  ''';

  /// Which add-ons each item allows: one row per (item, add-on) pair.
  static const String _createMenuItemAddOns = '''
    CREATE TABLE menu_item_add_ons (
      menu_item_id TEXT NOT NULL REFERENCES menu_items(id) ON DELETE CASCADE,
      add_on_id    TEXT NOT NULL REFERENCES add_ons(id) ON DELETE CASCADE,
      PRIMARY KEY (menu_item_id, add_on_id)
    )
  ''';

  /// The add-ons on each sold line, copied at the time of sale (like the
  /// item's name and price in sale_items).
  static const String _createSaleItemAddOns = '''
    CREATE TABLE sale_item_add_ons (
      id           INTEGER PRIMARY KEY AUTOINCREMENT,
      sale_item_id INTEGER NOT NULL REFERENCES sale_items(id),
      name         TEXT NOT NULL,     -- copied at time of sale
      price        INTEGER NOT NULL   -- centavos, for one item
    )
  ''';

  /// Small app settings as key/value text, e.g. the owner PIN's hash.
  /// Settings that need their own columns (store details, VAT) get proper
  /// tables in phase 9; this is for single values.
  static const String _createAppSettings = '''
    CREATE TABLE app_settings (
      key   TEXT PRIMARY KEY,
      value TEXT NOT NULL
    )
  ''';

  /// Indexes added in version 3: finding an item's sizes, and a sold
  /// line's add-ons, quickly.
  static const List<String> _indexesAddedInV3 = [
    'CREATE INDEX idx_menu_item_sizes_item ON menu_item_sizes(menu_item_id)',
    'CREATE INDEX idx_sale_item_add_ons_item ON sale_item_add_ons(sale_item_id)',
  ];

  /// Columns added to `sales` in version 2 (phase 3). Used both by
  /// `_onCreate` (new installs) and `_onUpgrade` (existing installs), so the
  /// two can't drift apart.
  ///
  /// All are allowed to be empty (NULL) because sales saved before version 2
  /// have no payment details: we don't know how they were paid, and making
  /// up a value would make reports wrong. `discount_amount` is the exception:
  /// those old sales had no discount, so 0 is correct.
  static const List<String> _salesColumnsAddedInV2 = [
    'payment_method TEXT', // 'cash' or 'gcash'
    'cash_received INTEGER', // centavos, cash only
    'change_amount INTEGER', // centavos, 0 for GCash
    'discount_type TEXT', // 'senior_citizen', 'pwd' or NULL
    'discount_amount INTEGER NOT NULL DEFAULT 0', // centavos
    'discount_name TEXT', // customer name on the discount
    'discount_id_number TEXT', // Senior Citizen / PWD ID number
    'gcash_reference TEXT', // optional, typed by the cashier
  ];

  /// Columns added to `sale_items` in version 3 (phase 6). NULL for lines
  /// sold before sizes existed, and for one-size items.
  static const List<String> _saleItemsColumnsAddedInV3 = [
    'size_name TEXT', // "Large", copied at time of sale
  ];

  /// Dart note: these getters join a list into one piece of SQL text:
  /// "payment_method TEXT,\n cash_received INTEGER, ..."
  static String get _salesColumnsV2 =>
      _salesColumnsAddedInV2.join(',\n        ');
  static String get _saleItemsColumnsV3 =>
      _saleItemsColumnsAddedInV3.join(',\n        ');

  // ---------- Creating and upgrading ----------

  /// Runs only once: when the database file is first created.
  Future<void> _onCreate(Database db, int version) async {
    // A "batch" collects several commands and runs them in one go, which is
    // faster than running them one at a time.
    final batch = db.batch();

    // --- Menu ---
    batch.execute(_createCategories);
    batch.execute(_createMenuItems);
    batch.execute(_createMenuItemSizes);
    batch.execute(_createAddOns);
    batch.execute(_createMenuItemAddOns);

    // --- Sales ---
    // `AUTOINCREMENT` makes SQLite number sales 1, 2, 3, ... and never reuse
    // a number, so each order number stays unique.
    batch.execute('''
      CREATE TABLE sales (
        id                 INTEGER PRIMARY KEY AUTOINCREMENT,
        created_at         INTEGER NOT NULL,  -- milliseconds since 1970 (UTC)
        subtotal           INTEGER NOT NULL,  -- centavos
        total              INTEGER NOT NULL,  -- centavos, after discount
        $_salesColumnsV2
      )
    ''');

    // `REFERENCES sales(id)` links each line to its sale.
    // menu_item_id is deliberately NOT a link to menu_items: the owner may
    // delete a menu item later, and its old sales must stay.
    batch.execute('''
      CREATE TABLE sale_items (
        id           INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id      INTEGER NOT NULL REFERENCES sales(id),
        menu_item_id TEXT NOT NULL,
        name         TEXT NOT NULL,     -- copied at time of sale
        unit_price   INTEGER NOT NULL,  -- centavos, copied at time of sale
        quantity     INTEGER NOT NULL,
        line_total   INTEGER NOT NULL,  -- centavos
        $_saleItemsColumnsV3
      )
    ''');
    batch.execute(_createSaleItemAddOns);

    // An index is like the index at the back of a book: it lets SQLite find
    // rows fast without reading the whole table. These help with loading
    // an order's items and with daily reports.
    batch.execute('CREATE INDEX idx_sale_items_sale_id ON sale_items(sale_id)');
    batch.execute('CREATE INDEX idx_sales_created_at ON sales(created_at)');
    _indexesAddedInV3.forEach(batch.execute);

    // --- Settings ---
    batch.execute(_createAppSettings);

    // --- Seed the starter menu ---
    _insertMenu(batch, sampleMenu);

    // `noResult: true` means "don't send back a result for each command",
    // since we don't need them here.
    await batch.commit(noResult: true);
  }

  /// Adds every category, add-on and item of [menu] (with sizes and add-on
  /// links) to [batch], keeping their order.
  void _insertMenu(Batch batch, Menu menu) {
    // Dart note: `.indexed` gives (position, value) pairs, like JS
    // `array.entries()`, and `for (final (i, x) in ...)` unpacks each pair.
    for (final (i, category) in menu.categories.indexed) {
      batch.insert('categories', category.toMap(sortOrder: i));
    }
    for (final (i, addOn) in menu.addOns.indexed) {
      batch.insert('add_ons', addOn.toMap(sortOrder: i));
    }
    for (final (i, item) in menu.items.indexed) {
      batch.insert('menu_items', item.toMap(sortOrder: i));
      _insertItemOptions(batch, item);
    }
  }

  /// Adds [item]'s sizes and add-on links to [batch].
  void _insertItemOptions(Batch batch, MenuItem item) {
    for (final (i, size) in item.sizes.indexed) {
      batch.insert(
        'menu_item_sizes',
        size.toMap(menuItemId: item.id, sortOrder: i),
      );
    }
    for (final addOnId in item.addOnIds) {
      batch.insert('menu_item_add_ons', {
        'menu_item_id': item.id,
        'add_on_id': addOnId,
      });
    }
  }

  /// Runs when an existing database file has an older version than
  /// `_version` (the tablet had an older copy of the app). Each step changes
  /// the tables in place, so saved sales are kept.
  ///
  /// sqflite runs this inside a transaction: if any step fails, the database
  /// is left exactly as it was, still at the old version.
  ///
  /// The steps are separate `if`s (not `else if`), so a tablet that skipped
  /// several app updates runs every step it missed, in order.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final batch = db.batch();
      // `ALTER TABLE ... ADD COLUMN` adds an empty column to every existing
      // row without touching the data already there.
      for (final column in _salesColumnsAddedInV2) {
        batch.execute('ALTER TABLE sales ADD COLUMN $column');
      }
      await batch.commit(noResult: true);
    }

    if (oldVersion < 3) {
      await _upgradeToVersion3(db);
    }

    if (oldVersion < 4) {
      // A new, empty table: nothing existing changes. No PIN is set yet,
      // so the owner is asked to choose one the first time.
      await db.execute(_createAppSettings);
    }
  }

  /// Version 3 (phase 6) reshapes the menu:
  ///   - each item's category (a name) becomes a row in `categories`
  ///   - each item's single price becomes its one size, with no size name
  ///   - all items start as available; the add-on list starts empty
  /// Every item, its name, price, category and order are kept, and so is
  /// every sale. Items in an "Add-ons" category stay normal items; the owner
  /// can move them to the add-on list in Menu management.
  Future<void> _upgradeToVersion3(Database db) async {
    final oldItems = await db.query('menu_items', orderBy: 'sort_order, name');

    // One category per distinct name, in the order they first appear in the
    // menu (the same order the tabs had). Ids are 'cat-1', 'cat-2', ...
    //
    // Dart note: `putIfAbsent` adds the key only if it isn't there yet,
    // and a Dart Map keeps insertion order (like a JS Map).
    final categoryIds = <String, String>{};
    for (final row in oldItems) {
      categoryIds.putIfAbsent(
        row['category'] as String,
        () => 'cat-${categoryIds.length + 1}',
      );
    }

    final batch = db.batch();
    batch.execute(_createCategories);
    for (final (i, MapEntry(key: name, value: id))
        in categoryIds.entries.indexed) {
      batch.insert(
        'categories',
        MenuCategory(id: id, name: name).toMap(sortOrder: i),
      );
    }

    // SQLite can't change or drop a column on older Android versions, so the
    // menu_items table is rebuilt: rename the old one, create the new one,
    // copy the rows over, then drop the old one.
    batch.execute('ALTER TABLE menu_items RENAME TO menu_items_v2');
    batch.execute(_createMenuItems);
    batch.execute(_createMenuItemSizes);
    batch.execute(_createAddOns);
    batch.execute(_createMenuItemAddOns);
    for (final row in oldItems) {
      final item = MenuItem(
        id: row['id'] as String,
        name: row['name'] as String,
        categoryId: categoryIds[row['category'] as String]!,
        sizes: [MenuSize(name: '', price: row['price'] as int)],
      );
      batch.insert(
        'menu_items',
        item.toMap(sortOrder: row['sort_order'] as int),
      );
      batch.insert(
        'menu_item_sizes',
        item.defaultSize.toMap(menuItemId: item.id, sortOrder: 0),
      );
    }
    batch.execute('DROP TABLE menu_items_v2');

    // Sales: old lines get no size (NULL) and no add-ons.
    for (final column in _saleItemsColumnsAddedInV3) {
      batch.execute('ALTER TABLE sale_items ADD COLUMN $column');
    }
    batch.execute(_createSaleItemAddOns);
    _indexesAddedInV3.forEach(batch.execute);

    await batch.commit(noResult: true);
  }

  // ---------- Menu ----------

  /// The whole menu: categories, items (with sizes and add-ons) and the
  /// add-on list, each in the owner's order.
  Future<Menu> getMenu() async {
    final db = await _db;
    // db.query builds the SQL for us, e.g.
    //   SELECT * FROM categories ORDER BY sort_order, name
    final categoryRows = await db.query(
      'categories',
      orderBy: 'sort_order, name',
    );
    final itemRows = await db.query('menu_items', orderBy: 'sort_order, name');
    final sizeRows = await db.query(
      'menu_item_sizes',
      orderBy: 'sort_order, id',
    );
    final addOnRows = await db.query('add_ons', orderBy: 'sort_order, name');
    final linkRows = await db.query('menu_item_add_ons');

    // Group sizes and add-on links by item id, so each item can pick up its
    // own. Dart note: `<String, List<MenuSize>>{}` is an empty Map, and
    // `putIfAbsent(key, () => [])` returns the list for that key, creating
    // it first if needed.
    final sizesByItem = <String, List<MenuSize>>{};
    for (final row in sizeRows) {
      sizesByItem
          .putIfAbsent(row['menu_item_id'] as String, () => [])
          .add(MenuSize.fromMap(row));
    }
    final addOnIdsByItem = <String, List<String>>{};
    for (final row in linkRows) {
      addOnIdsByItem
          .putIfAbsent(row['menu_item_id'] as String, () => [])
          .add(row['add_on_id'] as String);
    }

    return Menu(
      categories: categoryRows.map(MenuCategory.fromMap).toList(),
      items: [
        for (final row in itemRows)
          MenuItem.fromMap(
            row,
            sizes: sizesByItem[row['id']] ?? const [],
            addOnIds: addOnIdsByItem[row['id']] ?? const [],
          ),
      ],
      addOns: addOnRows.map(AddOn.fromMap).toList(),
    );
  }

  /// Marks an item available (true) or sold out (false).
  Future<void> setItemAvailable(
    String itemId, {
    required bool isAvailable,
  }) async {
    final db = await _db;
    await db.update(
      'menu_items',
      {'is_available': isAvailable ? 1 : 0},
      where: 'id = ?',
      whereArgs: [itemId],
    );
    _menuChanged();
  }

  /// Saves a new order for the menu: [itemIds] is every item, in the order
  /// they should appear.
  Future<void> reorderMenuItems(List<String> itemIds) async {
    await _saveOrder('menu_items', itemIds);
    _menuChanged();
  }

  /// Sets `sort_order` 0, 1, 2... on the rows of [table] in the order of
  /// [ids], in one transaction, so the order is never left half-changed.
  Future<void> _saveOrder(String table, List<String> ids) async {
    final db = await _db;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final (i, id) in ids.indexed) {
        batch.update(
          table,
          {'sort_order': i},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// The `sort_order` for a new row at the end of [table].
  ///
  /// Dart note: `firstIntValue` reads the single number a query returns.
  /// `DatabaseExecutor` is either the database or a transaction, so this
  /// works inside both.
  static Future<int> _nextSortOrder(DatabaseExecutor db, String table) async {
    final last = Sqflite.firstIntValue(
      await db.rawQuery('SELECT MAX(sort_order) FROM $table'),
    );
    return (last ?? -1) + 1;
  }

  /// Adds a new item at the end of the menu and returns it with its new id.
  /// The id of [item] is ignored (pass '').
  ///
  /// The item, its sizes and its add-ons are saved in one transaction: all
  /// of it is saved, or (if anything fails) none of it.
  Future<MenuItem> addMenuItem(MenuItem item) async {
    _checkSizes(item);
    final db = await _db;
    final saved = item.copyWith(id: _newId('item'));
    await db.transaction((txn) async {
      final sortOrder = await _nextSortOrder(txn, 'menu_items');
      final batch = txn.batch();
      batch.insert('menu_items', saved.toMap(sortOrder: sortOrder));
      _insertItemOptions(batch, saved);
      await batch.commit(noResult: true);
    });
    _menuChanged();
    return saved;
  }

  /// Saves the owner's changes to an existing item: name, category, sizes
  /// and add-ons. Its place in the menu stays the same, and so does sold
  /// out (that is changed with [setItemAvailable] only).
  ///
  /// Sizes and add-on links are replaced as a whole: the old ones are
  /// deleted and the new ones inserted, in one transaction. Past sales are
  /// not affected, because they keep their own copy of names and prices.
  Future<void> updateMenuItem(MenuItem item) async {
    _checkSizes(item);
    final db = await _db;
    await db.transaction((txn) async {
      final changed = await txn.update(
        'menu_items',
        {'name': item.name, 'category_id': item.categoryId},
        where: 'id = ?',
        whereArgs: [item.id],
      );
      if (changed == 0) {
        // Dart note: `throw` inside a transaction undoes everything in it.
        throw StateError('No menu item with id "${item.id}"');
      }
      final batch = txn.batch();
      batch.delete(
        'menu_item_sizes',
        where: 'menu_item_id = ?',
        whereArgs: [item.id],
      );
      batch.delete(
        'menu_item_add_ons',
        where: 'menu_item_id = ?',
        whereArgs: [item.id],
      );
      _insertItemOptions(batch, item);
      await batch.commit(noResult: true);
    });
    _menuChanged();
  }

  /// Removes an item from the menu, with its sizes and add-on links
  /// (ON DELETE CASCADE). Past sales keep their own copy of the item, so
  /// sales history and reports are not affected.
  Future<void> deleteMenuItem(String itemId) async {
    final db = await _db;
    await db.delete('menu_items', where: 'id = ?', whereArgs: [itemId]);
    _menuChanged();
  }

  // ---------- Categories ----------

  /// Adds a category at the end of the list and returns it.
  Future<MenuCategory> addCategory(String name) async {
    final db = await _db;
    final category = MenuCategory(id: _newId('cat'), name: name);
    await db.transaction((txn) async {
      final sortOrder = await _nextSortOrder(txn, 'categories');
      await txn.insert('categories', category.toMap(sortOrder: sortOrder));
    });
    _menuChanged();
    return category;
  }

  /// Renames a category. Its items stay in it (they link to the id, not
  /// the name).
  Future<void> renameCategory(String categoryId, String name) async {
    final db = await _db;
    final changed = await db.update(
      'categories',
      {'name': name},
      where: 'id = ?',
      whereArgs: [categoryId],
    );
    if (changed == 0) {
      throw StateError('No category with id "$categoryId"');
    }
    _menuChanged();
  }

  /// Deletes an empty category. A category that still has items is
  /// refused, so items are never deleted (or left without a category) by
  /// accident: the owner moves or deletes them first.
  Future<void> deleteCategory(String categoryId) async {
    final db = await _db;
    await db.transaction((txn) async {
      final itemCount = Sqflite.firstIntValue(
        await txn.rawQuery(
          'SELECT COUNT(*) FROM menu_items WHERE category_id = ?',
          [categoryId],
        ),
      );
      if (itemCount != 0) {
        throw StateError('Category "$categoryId" still has $itemCount items');
      }
      await txn.delete('categories', where: 'id = ?', whereArgs: [categoryId]);
    });
    _menuChanged();
  }

  /// Saves a new order for the category tabs: [categoryIds] is every
  /// category, in order.
  Future<void> reorderCategories(List<String> categoryIds) async {
    await _saveOrder('categories', categoryIds);
    _menuChanged();
  }

  // ---------- Add-ons ----------

  /// Adds an add-on at the end of the shared list and returns it with its
  /// new id. The id of [addOn] is ignored (pass '').
  Future<AddOn> addAddOn(AddOn addOn) async {
    _checkAddOnPrice(addOn);
    final db = await _db;
    final saved = AddOn(
      id: _newId('addon'),
      name: addOn.name,
      price: addOn.price,
    );
    await db.transaction((txn) async {
      final sortOrder = await _nextSortOrder(txn, 'add_ons');
      await txn.insert('add_ons', saved.toMap(sortOrder: sortOrder));
    });
    _menuChanged();
    return saved;
  }

  /// Saves a new name or price. Items that offer it keep offering it; past
  /// sales keep the name and price they were sold with.
  Future<void> updateAddOn(AddOn addOn) async {
    _checkAddOnPrice(addOn);
    final db = await _db;
    final changed = await db.update(
      'add_ons',
      {'name': addOn.name, 'price': addOn.price},
      where: 'id = ?',
      whereArgs: [addOn.id],
    );
    if (changed == 0) {
      throw StateError('No add-on with id "${addOn.id}"');
    }
    _menuChanged();
  }

  /// Removes an add-on. Items stop offering it (their links are deleted
  /// with it, ON DELETE CASCADE); past sales keep their copy.
  Future<void> deleteAddOn(String addOnId) async {
    final db = await _db;
    await db.delete('add_ons', where: 'id = ?', whereArgs: [addOnId]);
    _menuChanged();
  }

  /// Saves a new order for the add-on list.
  Future<void> reorderAddOns(List<String> addOnIds) async {
    await _saveOrder('add_ons', addOnIds);
    _menuChanged();
  }

  /// Moves every item of a category into the add-on list, then deletes
  /// the (now empty) category. Returns the new add-ons.
  ///
  /// For tablets upgraded from version 2, where add-ons were ordinary
  /// items in an "Add-ons" category: "Oat Milk ₱35" becomes the add-on
  /// "Oat Milk +₱35". Each item's first size gives the price. No item
  /// offers the new add-ons yet; the owner picks them in each item's
  /// panel. Past sales are not touched (they keep their own copies).
  ///
  /// All in one transaction: if anything fails, nothing changes.
  Future<List<AddOn>> moveCategoryToAddOns(String categoryId) async {
    final db = await _db;
    final created = <AddOn>[];
    await db.transaction((txn) async {
      final items = await txn.query(
        'menu_items',
        where: 'category_id = ?',
        whereArgs: [categoryId],
        orderBy: 'sort_order, name',
      );
      var sortOrder = await _nextSortOrder(txn, 'add_ons');
      for (final row in items) {
        final itemId = row['id'] as String;
        final sizes = await txn.query(
          'menu_item_sizes',
          where: 'menu_item_id = ?',
          whereArgs: [itemId],
          orderBy: 'sort_order, id',
          limit: 1,
        );
        final addOn = AddOn(
          id: _newId('addon'),
          name: row['name'] as String,
          price: sizes.isEmpty ? 0 : sizes.first['price'] as int,
        );
        await txn.insert('add_ons', addOn.toMap(sortOrder: sortOrder++));
        await txn.delete('menu_items', where: 'id = ?', whereArgs: [itemId]);
        created.add(addOn);
      }
      await txn.delete('categories', where: 'id = ?', whereArgs: [categoryId]);
    });
    _menuChanged();
    return created;
  }

  void _checkAddOnPrice(AddOn addOn) {
    if (addOn.price < 0) {
      throw ArgumentError('"${addOn.name}" has a negative price');
    }
  }

  // ---------- Helpers ----------

  /// Every item needs at least one size, and prices can't be negative.
  /// The edit panel checks this too; this is the last line of defence.
  void _checkSizes(MenuItem item) {
    if (item.sizes.isEmpty) {
      throw ArgumentError('"${item.name}" needs at least one size');
    }
    if (item.sizes.any((size) => size.price < 0)) {
      throw ArgumentError('"${item.name}" has a negative price');
    }
  }

  /// A new random id like "item-3f9c0a7b12de4e5f".
  ///
  /// Random (not 1, 2, 3...) so that ids made on different tablets won't
  /// clash when cloud sync comes later. Random.secure uses the system's
  /// strong random numbers.
  static String _newId(String prefix) {
    final random = Random.secure();
    final hex = [
      for (var i = 0; i < 8; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    return '$prefix-$hex';
  }

  // ---------- Settings ----------

  /// The stored value for [key], or null if it was never set.
  Future<String?> getSetting(String key) async {
    final db = await _db;
    final rows = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [key],
    );
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  /// Saves [value] for [key], replacing any old value.
  Future<void> setSetting(String key, String value) async {
    final db = await _db;
    await db.insert('app_settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------- Sales ----------

  /// Saves a sale with all its items and their add-ons. Returns the new
  /// sale's id (the order number).
  ///
  /// Everything happens inside a *transaction*: either the sale and every
  /// one of its items are saved, or (if anything fails halfway, like the
  /// app crashing) nothing is saved. You never end up with a sale that is
  /// missing items.
  Future<int> insertSale(Sale sale) async {
    final db = await _db;
    return db.transaction((txn) async {
      // Inside a transaction, always use `txn`, not `db`. Using `db` here
      // would wait for the transaction to finish, and it never would.
      // insert() returns the id SQLite gave the new row.
      final saleId = await txn.insert('sales', sale.toMap());

      for (final item in sale.items) {
        final saleItemId = await txn.insert(
          'sale_items',
          item.toMap(saleId: saleId),
        );
        for (final addOn in item.addOns) {
          await txn.insert(
            'sale_item_add_ons',
            addOn.toMap(saleItemId: saleItemId),
          );
        }
      }
      return saleId;
    });
  }

  /// Loads one saved sale with its items, or `null` if there is no sale
  /// with that id. Used for receipts (and sales history later).
  Future<Sale?> getSale(int id) async {
    final db = await _db;

    // The `?` in the where text is filled in with the value from
    // `whereArgs`. Always do this instead of gluing values into the SQL
    // string: sqflite escapes the value safely for you.
    final saleRows = await db.query('sales', where: 'id = ?', whereArgs: [id]);
    if (saleRows.isEmpty) {
      return null;
    }

    final itemRows = await db.query(
      'sale_items',
      where: 'sale_id = ?',
      whereArgs: [id],
      orderBy: 'id',
    );

    // All add-ons of this sale's lines in one query, grouped by line.
    final addOnRows = await db.rawQuery(
      '''
      SELECT * FROM sale_item_add_ons
      WHERE sale_item_id IN (SELECT id FROM sale_items WHERE sale_id = ?)
      ORDER BY id
      ''',
      [id],
    );
    final addOnsByItem = <int, List<SaleAddOn>>{};
    for (final row in addOnRows) {
      addOnsByItem
          .putIfAbsent(row['sale_item_id'] as int, () => [])
          .add(SaleAddOn.fromMap(row));
    }

    final items = [
      for (final row in itemRows)
        SaleItem.fromMap(row, addOns: addOnsByItem[row['id']] ?? const []),
    ];
    return Sale.fromMap(saleRows.first, items);
  }

  /// Closes the database. The app itself doesn't need to call this (the
  /// OS closes it when the app quits), but tests do.
  Future<void> close() async {
    final database = _database;
    _database = null;
    if (database != null) {
      await (await database).close();
    }
  }
}
