import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'package:pos_flutter/models/add_on.dart';
import 'package:pos_flutter/models/audit_entry.dart';
import 'package:pos_flutter/models/backup_info.dart';
import 'package:pos_flutter/models/menu.dart';
import 'package:pos_flutter/models/menu_category.dart';
import 'package:pos_flutter/models/menu_item.dart';
import 'package:pos_flutter/models/sale.dart';
import 'package:pos_flutter/models/sale_reversal.dart';
import 'package:pos_flutter/models/sales_history.dart';
import 'package:pos_flutter/models/staff_member.dart';
import 'package:pos_flutter/services/audit_details.dart';
import 'package:pos_flutter/services/sample_menu.dart';
import 'package:pos_flutter/utils/currency.dart';
import 'package:pos_flutter/utils/order_number.dart';

/// Everything that reads or writes the local SQLite database goes through
/// this class, so the screens never need to write SQL themselves.
///
/// HOW IT WORKS (short version)
/// - SQLite is a small database stored as a single file on the tablet
///   (here `pos.db`). It works fully offline.
/// - The file is created the first time the app runs. At that moment
///   `_onCreate` builds the tables and copies in the sample menu ("seeding").
///   On every later launch the existing file is just opened.
/// - The database has a version number (`version`). When a later phase
///   needs a new column or table, we bump the number and add an
///   `onUpgrade` step that changes existing databases without losing sales.
///
/// Dart note: `import ... as p` gives a package a short prefix, so its
/// functions are called as `p.join(...)`. It's like
/// `import * as p from 'path'` in JS.
class DatabaseService {
  /// Normally you call `DatabaseService()` with no arguments.
  ///
  /// The optional arguments exist for automated tests: `factory` and `path`
  /// let a test use a throwaway database on the PC instead of the real one
  /// on the tablet, and `clock` lets it choose what "now" is.
  ///
  /// Dart note: the part after the `:` is an "initializer list". It sets
  /// fields before the object is ready. `a ?? b` means "a, or b if a is
  /// null", the same as in JS.
  DatabaseService({
    DatabaseFactory? factory,
    String? path,
    DateTime Function()? clock,
  }) : _factory = factory ?? databaseFactory,
       _customPath = path,
       _clock = clock ?? DateTime.now;

  static const String _fileName = 'pos.db';

  /// Bump this when the table layout changes (see the class comment).
  ///
  /// History:
  ///   1  phase 2: menu_items, sales, sale_items
  ///   2  phase 3: payment and Senior/PWD discount columns on sales
  ///   3  phase 6: categories, sizes, add-ons and sold out on the menu;
  ///               size and add-ons on sold items
  ///   4  phase 6: app_settings (the owner PIN)
  ///   5  phase 8: sale status, sale_reversals (voids and refunds),
  ///               audit_log
  ///   6  phase 9: discount_vat_exempt on sales (VAT-exempt Senior/PWD
  ///               discount at VAT-registered stores)
  ///   7  phase 9: staff (owner and cashiers, the owner PIN moves here from
  ///               app_settings); cashier_id on sales, sale_reversals and
  ///               audit_log
  ///
  /// Public so tests can check an upgraded file ends at this version.
  static const int version = 7;

  final DatabaseFactory _factory;
  final String? _customPath;

  /// Where "now" comes from, for audit entries and void/refund times.
  final DateTime Function() _clock;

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

  /// Goes up by one when a sale is saved, voided or refunded, so Sales
  /// history (which stays open in the background) can reload.
  final ValueNotifier<int> salesRevision = ValueNotifier(0);

  /// The id of the staff member signed in at the lock screen, or null while
  /// nobody is. StaffService sets it on sign-in and clears it on Lock.
  ///
  /// Every new sale, void, refund and activity log entry is stamped with it
  /// (their `cashier_id`), here in one place, so no screen can forget.
  String? signedInStaffId;

  /// The current time, from the same clock as the database's own records.
  /// Screens use it for "Today", so tests can pick what today is.
  DateTime now() => _clock();

  /// Dart note: `??=` means "if this is null, set it to the right side".
  /// So the first call opens the database and later calls reuse it.
  Future<Database> get _db => _database ??= _open();

  /// Where the database file is.
  Future<String> filePath() async {
    // getDatabasesPath() is the app's private folder for database files.
    // p.join adds the right "/" between folder and file name.
    return _customPath ?? p.join(await _factory.getDatabasesPath(), _fileName);
  }

  Future<Database> _open() async {
    return _factory.openDatabase(
      await filePath(),
      options: OpenDatabaseOptions(
        version: version,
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

  /// Voids and refunds: one row per voided or refunded sale. The sale row
  /// itself is never edited (only its status), so this row is the record of
  /// who did it, when, why and for how much.
  ///
  /// `UNIQUE` on sale_id makes SQLite refuse a second void or refund of the
  /// same sale, even if the app had a bug that tried.
  static const String _createSaleReversals = '''
    CREATE TABLE sale_reversals (
      id         INTEGER PRIMARY KEY AUTOINCREMENT,
      sale_id    INTEGER NOT NULL UNIQUE REFERENCES sales(id),
      type       TEXT NOT NULL,     -- 'void' or 'refund'
      reason     TEXT NOT NULL,     -- 'wrong_item', 'other', ...
      note       TEXT,              -- typed by the owner, required for 'other'
      amount     INTEGER NOT NULL,  -- centavos
      actor      TEXT NOT NULL,     -- 'owner' or 'cashier'
      created_at INTEGER NOT NULL   -- milliseconds since 1970 (UTC)
    )
  ''';

  /// The activity log: who did what, and when. Rows are only ever added.
  static const String _createAuditLog = '''
    CREATE TABLE audit_log (
      id         INTEGER PRIMARY KEY AUTOINCREMENT,
      created_at INTEGER NOT NULL,  -- milliseconds since 1970 (UTC)
      actor      TEXT NOT NULL,     -- 'owner' or 'cashier'
      action     TEXT NOT NULL,     -- 'sale_voided', 'price_changed', ...
      details    TEXT NOT NULL,     -- short readable text, may be ''
      related_id TEXT               -- sale number, menu item id, ... or NULL
    )
  ''';

  /// Columns added to `sales` in version 5 (phase 8). Every existing sale
  /// was paid (voids didn't exist yet), so 'paid' is the right default.
  static const List<String> _salesColumnsAddedInV5 = [
    "status TEXT NOT NULL DEFAULT 'paid'", // 'paid', 'voided', 'refunded'
  ];

  /// Indexes added in version 5, so sales history can filter by status and
  /// the activity log by date without reading every row. (Sales already
  /// have an index on created_at from version 1.)
  static const List<String> _indexesAddedInV5 = [
    'CREATE INDEX idx_sales_status ON sales(status)',
    'CREATE INDEX idx_audit_log_created_at ON audit_log(created_at)',
  ];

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
  static String get _salesColumnsV5 =>
      _salesColumnsAddedInV5.join(',\n        ');
  static String get _salesColumnsV6 =>
      _salesColumnsAddedInV6.join(',\n        ');

  /// Columns added to `sales` in version 6 (phase 9). Every older sale
  /// with a discount used the flat 20% (VAT exemption didn't exist yet), so
  /// 0 is correct for all of them.
  static const List<String> _salesColumnsAddedInV6 = [
    // centavos: the VAT removed in a Senior/PWD discount; part of
    // discount_amount, not on top of it
    'discount_vat_exempt INTEGER NOT NULL DEFAULT 0',
  ];

  /// Staff profiles (version 7): the one owner and the cashiers.
  ///
  /// Only a hash of each PIN is stored (see utils/pin_hash.dart), and for
  /// the owner, a hash of the recovery code. Rows are never deleted: old
  /// sales point to them. `is_active` = 0 hides a cashier from the lock
  /// screen.
  static const String _createStaff = '''
    CREATE TABLE staff (
      id            TEXT PRIMARY KEY,
      name          TEXT NOT NULL,
      role          TEXT NOT NULL,     -- 'owner' or 'cashier'
      pin_hash      TEXT NOT NULL,
      recovery_hash TEXT,              -- owner only, NULL until created
      is_active     INTEGER NOT NULL DEFAULT 1,
      sort_order    INTEGER NOT NULL,
      created_at    INTEGER NOT NULL   -- milliseconds since 1970 (UTC)
    )
  ''';

  /// A "partial" unique index: it only covers rows where role = 'owner', so
  /// SQLite refuses a second owner row, while any number of cashiers is
  /// fine.
  static const String _indexOneOwner =
      "CREATE UNIQUE INDEX idx_staff_one_owner ON staff(role) "
      "WHERE role = 'owner'";

  /// Tables that get a `cashier_id` in version 7: who was signed in when a
  /// sale, void/refund or log entry was made. NULL for older rows (shown as
  /// "—"). New installs add it the same way as upgrades, see `_onCreate`.
  static const List<String> _tablesWithCashierId = [
    'sales',
    'sale_reversals',
    'audit_log',
  ];

  // SQLite needs a column added with REFERENCES to default to NULL, which
  // it does when no DEFAULT is given.
  static const String _cashierIdColumn = 'cashier_id TEXT REFERENCES staff(id)';

  /// The `app_settings` key the owner PIN hash used before version 7.
  static const String _oldOwnerPinKey = 'owner_pin_hash';

  /// Version 7's changes, shared by new installs and upgrades: the staff
  /// table, and cashier_id on the three tables.
  void _addVersion7Tables(Batch batch) {
    batch.execute(_createStaff);
    batch.execute(_indexOneOwner);
    for (final table in _tablesWithCashierId) {
      batch.execute('ALTER TABLE $table ADD COLUMN $_cashierIdColumn');
    }
  }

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
        $_salesColumnsV2,
        $_salesColumnsV5,
        $_salesColumnsV6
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
    batch.execute(_createSaleReversals);

    // --- Settings and activity log ---
    batch.execute(_createAppSettings);
    batch.execute(_createAuditLog);
    _indexesAddedInV5.forEach(batch.execute);

    // --- Staff ---
    // Empty: the lock screen asks the owner to set up their profile first.
    _addVersion7Tables(batch);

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
  /// `version` (the tablet had an older copy of the app). Each step changes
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

    if (oldVersion < 5) {
      // Two new, empty tables, and a status on each sale. Every existing
      // sale becomes 'paid' (the column default); nothing else changes.
      final batch = db.batch();
      for (final column in _salesColumnsAddedInV5) {
        batch.execute('ALTER TABLE sales ADD COLUMN $column');
      }
      batch.execute(_createSaleReversals);
      batch.execute(_createAuditLog);
      _indexesAddedInV5.forEach(batch.execute);
      await batch.commit(noResult: true);
    }

    if (oldVersion < 6) {
      // One new column on sales. Existing sales get 0 (no VAT exemption),
      // which is how their discounts were worked out; nothing else changes.
      for (final column in _salesColumnsAddedInV6) {
        await db.execute('ALTER TABLE sales ADD COLUMN $column');
      }
    }

    if (oldVersion < 7) {
      await _upgradeToVersion7(db);
    }
  }

  /// Version 7 (phase 9) adds staff profiles:
  ///   - the staff table, and an empty cashier_id on sales, voids/refunds
  ///     and the activity log (older rows show "—"),
  ///   - the owner PIN moves from app_settings to an owner profile named
  ///     "Owner" (renamable in Settings). Same hash, so the PIN the owner
  ///     knows keeps working. No recovery code yet: Settings offers to
  ///     create one.
  /// A tablet that never set an owner PIN gets no owner row; the lock
  /// screen asks for one, as on a new install.
  Future<void> _upgradeToVersion7(Database db) async {
    final pinRows = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [_oldOwnerPinKey],
    );

    final batch = db.batch();
    _addVersion7Tables(batch);
    if (pinRows.isNotEmpty) {
      batch.insert('staff', {
        'id': _newId('staff'),
        'name': 'Owner',
        'role': 'owner',
        'pin_hash': pinRows.first['value'],
        'is_active': 1,
        'sort_order': 0,
        'created_at': _clock().millisecondsSinceEpoch,
      });
      // Moved, not copied: one place for the PIN, so they can't disagree.
      batch.delete(
        'app_settings',
        where: 'key = ?',
        whereArgs: [_oldOwnerPinKey],
      );
    }
    await batch.commit(noResult: true);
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

  // Every menu change below also writes an entry to the activity log, in
  // the same transaction: the change and its log entry are saved together
  // or not at all. Menu management is owner-only, so the actor is the
  // owner.

  /// Marks an item available (true) or sold out (false).
  Future<void> setItemAvailable(
    String itemId, {
    required bool isAvailable,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      final name = await _nameOf(txn, 'menu_items', itemId);
      final changed = await txn.update(
        'menu_items',
        {'is_available': isAvailable ? 1 : 0},
        where: 'id = ?',
        whereArgs: [itemId],
      );
      if (changed > 0) {
        await _log(
          txn,
          isAvailable ? AuditAction.itemAvailable : AuditAction.itemSoldOut,
          details: name ?? '',
          relatedId: itemId,
        );
      }
    });
    _menuChanged();
  }

  /// Saves a new order for the menu: [itemIds] is every item, in the order
  /// they should appear.
  Future<void> reorderMenuItems(List<String> itemIds) async {
    await _saveOrder('menu_items', itemIds, AuditAction.itemsReordered);
    _menuChanged();
  }

  /// Sets `sort_order` 0, 1, 2... on the rows of [table] in the order of
  /// [ids], in one transaction, so the order is never left half-changed.
  /// Logs [action].
  Future<void> _saveOrder(
    String table,
    List<String> ids,
    AuditAction action,
  ) async {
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
      await _log(txn, action);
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
      await _log(
        txn,
        AuditAction.itemAdded,
        details: '${saved.name}: ${describeSizes(saved.sizes)}',
        relatedId: saved.id,
      );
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
  ///
  /// The log gets an "Item edited" entry if the name, category, sizes or
  /// add-ons changed, and a separate "Price changed" entry if any size's
  /// price changed, so price changes are easy to find.
  Future<void> updateMenuItem(MenuItem item) async {
    _checkSizes(item);
    final db = await _db;
    await db.transaction((txn) async {
      final before = await _loadItem(txn, item.id);
      if (before == null) {
        // Dart note: `throw` inside a transaction undoes everything in it.
        throw StateError('No menu item with id "${item.id}"');
      }
      await txn.update(
        'menu_items',
        {'name': item.name, 'category_id': item.categoryId},
        where: 'id = ?',
        whereArgs: [item.id],
      );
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

      final categoryNames = {
        for (final row in await txn.query('categories'))
          row['id'] as String: row['name'] as String,
      };
      final edits = describeItemEdits(
        before,
        item,
        categoryName: (id) => categoryNames[id] ?? id,
      );
      if (edits != null) {
        await _log(
          txn,
          AuditAction.itemEdited,
          details: edits,
          relatedId: item.id,
        );
      }
      final priceChanges = describePriceChanges(before, item);
      if (priceChanges != null) {
        await _log(
          txn,
          AuditAction.priceChanged,
          details: priceChanges,
          relatedId: item.id,
        );
      }
    });
    _menuChanged();
  }

  /// Removes an item from the menu, with its sizes and add-on links
  /// (ON DELETE CASCADE). Past sales keep their own copy of the item, so
  /// sales history and reports are not affected.
  Future<void> deleteMenuItem(String itemId) async {
    final db = await _db;
    await db.transaction((txn) async {
      final item = await _loadItem(txn, itemId);
      if (item == null) return;
      await txn.delete('menu_items', where: 'id = ?', whereArgs: [itemId]);
      await _log(
        txn,
        AuditAction.itemDeleted,
        details: '${item.name}: ${describeSizes(item.sizes)}',
        relatedId: itemId,
      );
    });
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
      await _log(
        txn,
        AuditAction.categoryAdded,
        details: name,
        relatedId: category.id,
      );
    });
    _menuChanged();
    return category;
  }

  /// Renames a category. Its items stay in it (they link to the id, not
  /// the name).
  Future<void> renameCategory(String categoryId, String name) async {
    final db = await _db;
    await db.transaction((txn) async {
      final oldName = await _nameOf(txn, 'categories', categoryId);
      if (oldName == null) {
        throw StateError('No category with id "$categoryId"');
      }
      await txn.update(
        'categories',
        {'name': name},
        where: 'id = ?',
        whereArgs: [categoryId],
      );
      if (oldName != name) {
        await _log(
          txn,
          AuditAction.categoryRenamed,
          details: '"$oldName" → "$name"',
          relatedId: categoryId,
        );
      }
    });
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
      final name = await _nameOf(txn, 'categories', categoryId);
      if (name == null) return;
      await txn.delete('categories', where: 'id = ?', whereArgs: [categoryId]);
      await _log(
        txn,
        AuditAction.categoryDeleted,
        details: name,
        relatedId: categoryId,
      );
    });
    _menuChanged();
  }

  /// Saves a new order for the category tabs: [categoryIds] is every
  /// category, in order.
  Future<void> reorderCategories(List<String> categoryIds) async {
    await _saveOrder(
      'categories',
      categoryIds,
      AuditAction.categoriesReordered,
    );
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
      await _log(
        txn,
        AuditAction.addOnAdded,
        details: '${saved.name} ${formatPeso(saved.price)}',
        relatedId: saved.id,
      );
    });
    _menuChanged();
    return saved;
  }

  /// Saves a new name or price. Items that offer it keep offering it; past
  /// sales keep the name and price they were sold with.
  ///
  /// A new name is logged as "Add-on edited", a new price as "Price
  /// changed" (like item prices).
  Future<void> updateAddOn(AddOn addOn) async {
    _checkAddOnPrice(addOn);
    final db = await _db;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'add_ons',
        where: 'id = ?',
        whereArgs: [addOn.id],
      );
      if (rows.isEmpty) {
        throw StateError('No add-on with id "${addOn.id}"');
      }
      final before = AddOn.fromMap(rows.first);
      await txn.update(
        'add_ons',
        {'name': addOn.name, 'price': addOn.price},
        where: 'id = ?',
        whereArgs: [addOn.id],
      );
      if (before.name != addOn.name) {
        await _log(
          txn,
          AuditAction.addOnEdited,
          details: '"${before.name}" → "${addOn.name}"',
          relatedId: addOn.id,
        );
      }
      if (before.price != addOn.price) {
        await _log(
          txn,
          AuditAction.priceChanged,
          details:
              '${addOn.name} (add-on): ${formatPeso(before.price)} → '
              '${formatPeso(addOn.price)}',
          relatedId: addOn.id,
        );
      }
    });
    _menuChanged();
  }

  /// Removes an add-on. Items stop offering it (their links are deleted
  /// with it, ON DELETE CASCADE); past sales keep their copy.
  Future<void> deleteAddOn(String addOnId) async {
    final db = await _db;
    await db.transaction((txn) async {
      final name = await _nameOf(txn, 'add_ons', addOnId);
      if (name == null) return;
      await txn.delete('add_ons', where: 'id = ?', whereArgs: [addOnId]);
      await _log(
        txn,
        AuditAction.addOnDeleted,
        details: name,
        relatedId: addOnId,
      );
    });
    _menuChanged();
  }

  /// Saves a new order for the add-on list.
  Future<void> reorderAddOns(List<String> addOnIds) async {
    await _saveOrder('add_ons', addOnIds, AuditAction.addOnsReordered);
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
      final categoryName = await _nameOf(txn, 'categories', categoryId);
      await txn.delete('categories', where: 'id = ?', whereArgs: [categoryId]);
      await _log(
        txn,
        AuditAction.categoryMovedToAddOns,
        details:
            '${categoryName ?? categoryId}: '
            '${created.map((a) => a.name).join(', ')}',
        relatedId: categoryId,
      );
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

  /// Writes one activity log entry. Pass the transaction ([txn]) so the
  /// entry is saved together with the change it describes.
  ///
  /// Dart note: `Object?` accepts any value, so callers can pass a sale
  /// number (int) or a menu id (String); it is saved as text.
  Future<void> _log(
    DatabaseExecutor txn,
    AuditAction action, {
    String details = '',
    Object? relatedId,
    AuditActor actor = AuditActor.owner,
  }) async {
    final entry = AuditEntry(
      createdAt: _clock(),
      actor: actor,
      action: action,
      details: details,
      relatedId: relatedId?.toString(),
      cashierId: signedInStaffId,
    );
    await txn.insert('audit_log', entry.toMap());
  }

  /// The `name` of the row with [id] in [table], or null if there is none.
  static Future<String?> _nameOf(
    DatabaseExecutor db,
    String table,
    String id,
  ) async {
    final rows = await db.query(
      table,
      columns: ['name'],
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : rows.first['name'] as String;
  }

  /// One menu item with its sizes and add-on ids, or null if there is none.
  static Future<MenuItem?> _loadItem(DatabaseExecutor db, String id) async {
    final rows = await db.query('menu_items', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    final sizeRows = await db.query(
      'menu_item_sizes',
      where: 'menu_item_id = ?',
      whereArgs: [id],
      orderBy: 'sort_order, id',
    );
    final linkRows = await db.query(
      'menu_item_add_ons',
      where: 'menu_item_id = ?',
      whereArgs: [id],
    );
    return MenuItem.fromMap(
      rows.first,
      sizes: sizeRows.map(MenuSize.fromMap).toList(),
      addOnIds: [for (final row in linkRows) row['add_on_id'] as String],
    );
  }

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

  /// Removes [key] from the settings (nothing happens if it isn't there).
  Future<void> deleteSetting(String key) async {
    final db = await _db;
    await db.delete('app_settings', where: 'key = ?', whereArgs: [key]);
  }

  /// When the first sale was made, or null if there are none yet. For the
  /// backup reminder: a tablet with no sales has nothing to lose.
  Future<DateTime?> firstSaleAt() async {
    final db = await _db;
    final rows = await db.rawQuery(
      'SELECT MIN(created_at) AS first FROM sales',
    );
    final first = rows.first['first'] as int?;
    return first == null ? null : DateTime.fromMillisecondsSinceEpoch(first);
  }

  // ---------- Backup files ----------
  //
  // A backup is a copy of the whole database file. BackupService decides
  // where backups go and when; these methods do the file work, because
  // they need to close and reopen the database around it.

  /// Copies the database to [destination] and writes [createdAt] into the
  /// copy (see [backupCreatedAtKey]).
  ///
  /// The database is closed first, so everything is in the file. It opens
  /// again by itself the next time it's used.
  Future<void> copyDatabaseTo(String destination, DateTime createdAt) async {
    final source = await filePath();
    // Opening it first makes sure the file exists (on a brand new tablet
    // it is created on first use), then closing writes everything out.
    await _db;
    await close();
    await File(source).copy(destination);

    // Mark the copy (only the copy) with when it was made.
    final copy = await _factory.openDatabase(
      destination,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    try {
      await copy.insert('app_settings', {
        'key': backupCreatedAtKey,
        'value': '${createdAt.millisecondsSinceEpoch}',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } finally {
      await copy.close();
    }
  }

  /// Checks that [path] is a backup this app can restore, and reads what's
  /// in it. Throws a [BackupException] saying what's wrong if it isn't.
  ///
  /// Checked: it's an SQLite database, not damaged, has this app's tables,
  /// and isn't from a newer version of the app (older ones are fine: they
  /// get upgraded when restored).
  Future<BackupInfo> inspectBackup(String path) async {
    const notABackup = BackupException(
      "This file isn't a backup from this app. Choose a file named like "
      'pos-backup-2026-12-07-1530.db.',
    );

    // Every SQLite file starts with these 16 bytes; checking them first
    // avoids trying to open a photo or a PDF as a database.
    final file = File(path);
    if (!await file.exists() || await file.length() < 100) throw notABackup;
    final header = await file.openRead(0, 16).expand((bytes) => bytes).toList();
    if (String.fromCharCodes(header) != 'SQLite format 3\u0000') {
      throw notABackup;
    }

    final Database backup;
    try {
      backup = await _factory.openDatabase(
        path,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
    } catch (_) {
      throw notABackup;
    }
    try {
      final check = await backup.rawQuery('PRAGMA quick_check');
      if (check.isEmpty || check.first.values.first != 'ok') {
        throw const BackupException(
          'This backup file is damaged and cannot be restored. Try an '
          'older backup.',
        );
      }

      final fileVersion = await backup.getVersion();
      final tables = {
        for (final row in await backup.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        ))
          row['name'] as String,
      };
      // The tables every version of the app has had since version 1.
      if (fileVersion < 1 ||
          !tables.containsAll(['menu_items', 'sales', 'sale_items'])) {
        throw notABackup;
      }
      if (fileVersion > version) {
        throw const BackupException(
          'This backup was made by a newer version of the app. Update the '
          'app on this tablet first, then restore it.',
        );
      }

      final counts = await backup.rawQuery(
        'SELECT COUNT(*) AS orders, MAX(created_at) AS last FROM sales',
      );
      final last = counts.first['last'] as int?;

      DateTime? createdAt;
      if (tables.contains('app_settings')) {
        final rows = await backup.query(
          'app_settings',
          where: 'key = ?',
          whereArgs: [backupCreatedAtKey],
        );
        final millis = rows.isEmpty
            ? null
            : int.tryParse(rows.first['value'] as String);
        if (millis != null) {
          createdAt = DateTime.fromMillisecondsSinceEpoch(millis);
        }
      }

      return BackupInfo(
        databaseVersion: fileVersion,
        createdAt: createdAt,
        orderCount: counts.first['orders'] as int,
        lastOrderAt: last == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(last),
      );
    } on DatabaseException {
      throw notABackup;
    } finally {
      await backup.close();
    }
  }

  /// Replaces all data with the backup at [source] (checked first with
  /// [inspectBackup]) and opens it, upgrading it if it's from an older
  /// version of the app. Throws if it can't be opened.
  Future<void> replaceDatabaseWith(String source) async {
    final target = await filePath();
    await close();
    // Leftover journal files belong to the old data; SQLite would try to
    // apply them to the new file.
    for (final suffix in ['-wal', '-shm', '-journal']) {
      final leftover = File('$target$suffix');
      if (await leftover.exists()) await leftover.delete();
    }
    await File(source).copy(target);
    // Open it now (runs any upgrade), so a problem shows up here.
    try {
      await _db;
    } catch (_) {
      // Forget the failed open, so the next try (putting the old data
      // back) opens the file again.
      _database = null;
      rethrow;
    }
    // Screens showing the menu or sales reload.
    _menuChanged();
    salesRevision.value++;
  }

  /// Every stored setting as key → value (the owner PIN's hash included;
  /// AppSettings.fromMap picks out only the keys it knows).
  Future<Map<String, String>> getAllSettings() async {
    final db = await _db;
    final rows = await db.query('app_settings');
    return {
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
  }

  /// Saves several settings at once and writes one activity log entry
  /// ([auditDetails], e.g. 'Store name: "A" → "B"'). Both happen in one
  /// transaction: the change is never saved without its log entry.
  ///
  /// Never pass PINs here: their hashes are saved with [setSetting] and
  /// must not end up in the log.
  Future<void> saveSettings(
    Map<String, String> values, {
    required String auditDetails,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      // Dart note: `MapEntry(:key, :value)` unpacks each entry into two
      // variables, like JS `for (const [key, value] of Object.entries(m))`.
      for (final MapEntry(:key, :value) in values.entries) {
        await txn.insert('app_settings', {
          'key': key,
          'value': value,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await _log(txn, AuditAction.settingsChanged, details: auditDetails);
    });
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
    final saleId = await db.transaction((txn) async {
      // Inside a transaction, always use `txn`, not `db`. Using `db` here
      // would wait for the transaction to finish, and it never would.
      // insert() returns the id SQLite gave the new row.
      // The signed-in staff member is recorded with the sale, unless the
      // sale already names one (tests do).
      final saleId = await txn.insert('sales', {
        ...sale.toMap(),
        'cashier_id': sale.cashierId ?? signedInStaffId,
      });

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
    salesRevision.value++;
    return saleId;
  }

  /// Loads one saved sale with its items, or `null` if there is no sale
  /// with that id. Used for receipts and the Sales history detail.
  Future<Sale?> getSale(int id) async {
    final db = await _db;

    // The `?` in the where text is filled in with the value from
    // `whereArgs`. Always do this instead of gluing values into the SQL
    // string: sqflite escapes the value safely for you.
    //
    // `LEFT JOIN staff` adds the cashier's name as `cashier_name`. LEFT
    // (not plain JOIN) keeps sales with no cashier (made before staff
    // profiles existed); their name is NULL.
    final saleRows = await db.rawQuery(
      '''
      SELECT sales.*, staff.name AS cashier_name
      FROM sales LEFT JOIN staff ON staff.id = sales.cashier_id
      WHERE sales.id = ?
      ''',
      [id],
    );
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

    // The void or refund record, if there is one (at most one per sale).
    final reversalRows = await db.rawQuery(
      '''
      SELECT sale_reversals.*, staff.name AS cashier_name
      FROM sale_reversals
        LEFT JOIN staff ON staff.id = sale_reversals.cashier_id
      WHERE sale_reversals.sale_id = ?
      ''',
      [id],
    );
    return Sale.fromMap(
      saleRows.first,
      items,
      reversal: reversalRows.isEmpty
          ? null
          : SaleReversal.fromMap(reversalRows.first),
    );
  }

  // ---------- Voids and refunds ----------

  /// Voids or refunds the whole sale [saleId] and returns the record.
  ///
  /// This method only records it. Checking the owner PIN and asking
  /// "are you sure?" is the screen's job, before calling this.
  ///
  /// In one transaction it:
  ///   1. saves a `sale_reversals` row (who, when, why, how much),
  ///   2. changes the sale's status to voided or refunded,
  ///   3. writes an activity log entry.
  /// The sale itself (items, totals, payment) is never changed or deleted.
  ///
  /// Throws (and changes nothing) if the sale doesn't exist, was already
  /// voided or refunded, or the reason is "Other" without a note.
  Future<SaleReversal> reverseSale({
    required int saleId,
    required ReversalType type,
    required ReversalReason reason,
    String? note,
    AuditActor actor = AuditActor.owner,
  }) async {
    // Dart note: `?.trim()` trims only if note isn't null.
    final cleanNote = note?.trim();
    final hasNote = cleanNote != null && cleanNote.isNotEmpty;
    if (reason == ReversalReason.other && !hasNote) {
      throw ArgumentError('Please describe the reason.');
    }

    final db = await _db;
    final saved = await db.transaction((txn) async {
      final rows = await txn.query(
        'sales',
        columns: ['total', 'status'],
        where: 'id = ?',
        whereArgs: [saleId],
      );
      if (rows.isEmpty) {
        throw StateError('No sale #$saleId');
      }
      final status = SaleStatus.fromDbValue(rows.first['status'] as String);
      if (status != SaleStatus.paid) {
        throw StateError(
          'Sale #$saleId is already ${status.label.toLowerCase()}.',
        );
      }

      final reversal = SaleReversal(
        saleId: saleId,
        type: type,
        reason: reason,
        note: hasNote ? cleanNote : null,
        amount: rows.first['total'] as int,
        actor: actor,
        createdAt: _clock(),
        cashierId: signedInStaffId,
      );
      await txn.insert('sale_reversals', reversal.toMap());
      await txn.update(
        'sales',
        {'status': type.resultingStatus.dbValue},
        where: 'id = ?',
        whereArgs: [saleId],
      );
      await _log(
        txn,
        type == ReversalType.voidSale
            ? AuditAction.saleVoided
            : AuditAction.saleRefunded,
        details:
            'Order #$saleId, ${formatPeso(reversal.amount)}: '
            '${reversal.reasonText}',
        relatedId: saleId,
        actor: actor,
      );
      return reversal;
    });
    salesRevision.value++;
    return saved;
  }

  // ---------- Sales history ----------

  /// The WHERE part of the Sales history queries for [filter], with its
  /// `?` values. Shared by [getSalesPage] and [getSalesSummary], so the
  /// list and the summary line above it always agree.
  ///
  /// Dart note: `(String, List<Object?>)` is a *record*: two values
  /// returned together without making a class, a bit like returning
  /// `[where, args]` from a JS function, but with the types checked.
  static (String, List<Object?>) _salesWhere(SalesFilter filter) {
    final clauses = ['created_at >= ?', 'created_at < ?'];
    final args = <Object?>[
      filter.range.from.millisecondsSinceEpoch,
      filter.range.to.millisecondsSinceEpoch,
    ];

    final method = filter.paymentMethod;
    if (method != null) {
      clauses.add('payment_method = ?');
      args.add(method.dbValue);
    }

    final search = filter.search.trim();
    if (search.isNotEmpty) {
      // LIKE '%juan%' finds "Juan dela Cruz" (any case). `%` and `_` are
      // wildcards in LIKE, so if the cashier types them they are escaped
      // with a backslash to mean the plain character.
      final escaped = search.replaceAllMapped(
        RegExp(r'[\\%_]'),
        (match) => '\\${match[0]}',
      );
      final nameMatches = r"discount_name LIKE ? ESCAPE '\'";
      final orderNumber = parseOrderNumber(search);
      if (orderNumber != null) {
        clauses.add('(id = ? OR $nameMatches)');
        args.add(orderNumber);
      } else {
        clauses.add(nameMatches);
      }
      args.add('%$escaped%');
    }
    return (clauses.join(' AND '), args);
  }

  /// One page of Sales history rows for [filter], newest first. Pass
  /// [offset] = the number of rows already shown to get the next page.
  ///
  /// Only the columns the table shows are loaded (plus the item count), so
  /// a month of sales stays fast; the full sale is loaded with [getSale]
  /// when a row is tapped.
  Future<List<SaleListEntry>> getSalesPage(
    SalesFilter filter, {
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await _db;
    // Dart note: this "destructures" the record into two variables, like
    // `const [where, args] = salesWhere(filter)` in JS.
    final (where, args) = _salesWhere(filter);
    final rows = await db.rawQuery(
      '''
      SELECT id, created_at, total, status, payment_method, discount_type,
             (SELECT COALESCE(SUM(quantity), 0) FROM sale_items
              WHERE sale_id = sales.id) AS item_count
      FROM sales
      WHERE $where
      ORDER BY created_at DESC, id DESC
      LIMIT ? OFFSET ?
      ''',
      [...args, limit, offset],
    );
    return rows.map(SaleListEntry.fromMap).toList();
  }

  /// The counts and total for the line under "Sales history". Voided and
  /// refunded sales are counted separately and left out of the order
  /// count and the total.
  Future<SalesSummary> getSalesSummary(SalesFilter filter) async {
    final db = await _db;
    final (where, args) = _salesWhere(filter);
    // `CASE WHEN ... THEN ... ELSE 0 END` counts or adds up only the rows
    // that match, all in one pass over the table.
    final rows = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN status = ? THEN 1 ELSE 0 END), 0)
          AS paid_count,
        COALESCE(SUM(CASE WHEN status = ? THEN total ELSE 0 END), 0)
          AS paid_total,
        COALESCE(SUM(CASE WHEN status = ? THEN 1 ELSE 0 END), 0)
          AS voided_count,
        COALESCE(SUM(CASE WHEN status = ? THEN 1 ELSE 0 END), 0)
          AS refunded_count
      FROM sales
      WHERE $where
      ''',
      [
        SaleStatus.paid.dbValue,
        SaleStatus.paid.dbValue,
        SaleStatus.voided.dbValue,
        SaleStatus.refunded.dbValue,
        ...args,
      ],
    );
    final row = rows.single;
    return SalesSummary(
      paidCount: row['paid_count'] as int,
      paidTotal: row['paid_total'] as int,
      voidedCount: row['voided_count'] as int,
      refundedCount: row['refunded_count'] as int,
    );
  }

  // ---------- Activity log ----------

  /// Adds an entry to the activity log, for events that don't change the
  /// database otherwise (owner mode unlocked, a wrong PIN).
  Future<void> addAuditEntry(
    AuditAction action, {
    required AuditActor actor,
    String details = '',
    Object? relatedId,
  }) async {
    final db = await _db;
    await _log(
      db,
      action,
      actor: actor,
      details: details,
      relatedId: relatedId,
    );
  }

  /// Activity log entries from [from] up to (not including) [to], newest
  /// first. [limit] and [offset] load a long log a page at a time.
  Future<List<AuditEntry>> getAuditLog({
    required DateTime from,
    required DateTime to,
    int limit = 100,
    int offset = 0,
  }) async {
    final db = await _db;
    // The staff name comes along as `cashier_name` (see getSale).
    final rows = await db.rawQuery(
      '''
      SELECT audit_log.*, staff.name AS cashier_name
      FROM audit_log LEFT JOIN staff ON staff.id = audit_log.cashier_id
      WHERE audit_log.created_at >= ? AND audit_log.created_at < ?
      ORDER BY audit_log.created_at DESC, audit_log.id DESC
      LIMIT ? OFFSET ?
      ''',
      // Newest first; `id` breaks ties between entries in the same
      // millisecond so they keep the order they were written in.
      [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch, limit, offset],
    );
    return rows.map(AuditEntry.fromMap).toList();
  }

  // ---------- Staff ----------
  //
  // These only read and write rows. The rules (PIN format, unique names,
  // one owner, lockout after wrong PINs) are in StaffService, which is the
  // only caller. PIN hashes never leave StaffService and this class.

  /// Every staff member: the owner first, then cashiers in the order they
  /// were added. Inactive ones included; the lock screen filters them out.
  Future<List<StaffMember>> getStaff() async {
    final db = await _db;
    final rows = await db.query(
      'staff',
      orderBy: "role = 'owner' DESC, sort_order, created_at",
    );
    return rows.map(StaffMember.fromMap).toList();
  }

  /// The stored PIN hash of [staffId], or null if there is no such person.
  Future<String?> getStaffPinHash(String staffId) =>
      _staffColumn(staffId, 'pin_hash');

  /// The owner's stored recovery code hash, or null if none was created.
  Future<String?> getRecoveryHash() async {
    final db = await _db;
    final rows = await db.query(
      'staff',
      columns: ['recovery_hash'],
      where: "role = 'owner'",
    );
    return rows.isEmpty ? null : rows.first['recovery_hash'] as String?;
  }

  Future<String?> _staffColumn(String staffId, String column) async {
    final db = await _db;
    final rows = await db.query(
      'staff',
      columns: [column],
      where: 'id = ?',
      whereArgs: [staffId],
    );
    return rows.isEmpty ? null : rows.first[column] as String?;
  }

  /// Adds a staff member and logs [action]. Returns the new profile.
  ///
  /// The owner row is only added once; SQLite's one-owner index refuses a
  /// second one.
  Future<StaffMember> insertStaff({
    required String name,
    required StaffRole role,
    required String pinHash,
    String? recoveryHash,
    required AuditAction action,
  }) async {
    final member = StaffMember(id: _newId('staff'), name: name, role: role);
    final db = await _db;
    await db.transaction((txn) async {
      await txn.insert('staff', {
        'id': member.id,
        'name': member.name,
        'role': role.dbValue,
        'pin_hash': pinHash,
        'recovery_hash': recoveryHash,
        'is_active': 1,
        'sort_order': await _nextSortOrder(txn, 'staff'),
        'created_at': _clock().millisecondsSinceEpoch,
      });
      await _log(
        txn,
        action,
        details: member.name,
        relatedId: member.id,
        actor: AuditActor.owner,
      );
    });
    return member;
  }

  /// Renames [member] and logs "old → new".
  Future<void> renameStaff(StaffMember member, String newName) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update(
        'staff',
        {'name': newName},
        where: 'id = ?',
        whereArgs: [member.id],
      );
      await _log(
        txn,
        AuditAction.staffRenamed,
        details: '${member.name} → $newName',
        relatedId: member.id,
      );
    });
  }

  /// Makes a cashier active or inactive, and logs it.
  Future<void> setStaffActive(StaffMember member, bool isActive) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update(
        'staff',
        {'is_active': isActive ? 1 : 0},
        where: 'id = ?',
        whereArgs: [member.id],
      );
      await _log(
        txn,
        isActive ? AuditAction.staffReactivated : AuditAction.staffDeactivated,
        details: member.name,
        relatedId: member.id,
      );
    });
  }

  /// Saves a new PIN hash for [member] (and, for the owner, a new recovery
  /// code hash), and logs [action]. The log says whose PIN it was, never
  /// the PIN.
  Future<void> setStaffPin(
    StaffMember member, {
    required String pinHash,
    String? recoveryHash,
    required AuditAction action,
    AuditActor actor = AuditActor.owner,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update(
        'staff',
        // Dart note: `'key': ?value` adds the entry only when value isn't
        // null, so a cashier's reset leaves recovery_hash alone.
        {'pin_hash': pinHash, 'recovery_hash': ?recoveryHash},
        where: 'id = ?',
        whereArgs: [member.id],
      );
      await _log(
        txn,
        action,
        details: member.name,
        relatedId: member.id,
        actor: actor,
      );
    });
  }

  /// Saves a new recovery code hash for the owner and logs it.
  Future<void> setRecoveryHash(String recoveryHash) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update('staff', {
        'recovery_hash': recoveryHash,
      }, where: "role = 'owner'");
      await _log(txn, AuditAction.recoveryCodeCreated);
    });
  }

  /// Closes the database. The app itself doesn't need to call this (the
  /// OS closes it when the app quits), but tests do.
  Future<void> close() async {
    final database = _database;
    _database = null;
    if (database == null) return;
    final Database open;
    try {
      open = await database;
    } catch (_) {
      return; // it never opened, so there is nothing to close
    }
    await open.close();
  }
}
