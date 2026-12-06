import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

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
  static const int _version = 2;

  final DatabaseFactory _factory;
  final String? _customPath;

  /// The open database, created the first time someone asks for it.
  ///
  /// We store the *Future* (like a JS Promise), not the Database itself.
  /// If two parts of the app ask for the database at the same moment,
  /// both wait for the same open call instead of opening the file twice.
  Future<Database>? _database;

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

  /// Runs only once: when the database file is first created.
  Future<void> _onCreate(Database db, int version) async {
    // A "batch" collects several commands and runs them in one go, which is
    // faster than running them one at a time.
    final batch = db.batch();

    // --- Tables ---
    // SQLite types used here:
    //   TEXT     a string
    //   INTEGER  a whole number (all money is whole centavos)
    // `NOT NULL` makes SQLite reject a row that leaves the column empty.
    // `PRIMARY KEY` is the unique id of each row.

    batch.execute('''
      CREATE TABLE menu_items (
        id         TEXT PRIMARY KEY,
        name       TEXT NOT NULL,
        price      INTEGER NOT NULL,  -- centavos: 14000 = ₱140.00
        category   TEXT NOT NULL,
        sort_order INTEGER NOT NULL   -- position in the menu grid
      )
    ''');

    // `AUTOINCREMENT` makes SQLite number sales 1, 2, 3, ... and never reuse
    // a number, so each order number stays unique.
    //
    // The payment/discount columns (version 2) must match what `_onUpgrade`
    // adds, column for column. A test checks this.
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
        line_total   INTEGER NOT NULL   -- centavos
      )
    ''');

    // An index is like the index at the back of a book: it lets SQLite find
    // rows fast without reading the whole table. These help with loading
    // an order's items and with daily reports (phase 6).
    batch.execute('CREATE INDEX idx_sale_items_sale_id ON sale_items(sale_id)');
    batch.execute('CREATE INDEX idx_sales_created_at ON sales(created_at)');

    // --- Seed the starter menu ---
    for (var i = 0; i < sampleMenu.length; i++) {
      batch.insert('menu_items', sampleMenu[i].toMap(sortOrder: i));
    }

    // `noResult: true` means "don't send back a result for each command",
    // since we don't need them here.
    await batch.commit(noResult: true);
  }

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

  /// The v2 columns as one piece of CREATE TABLE text:
  /// "payment_method TEXT,\n cash_received INTEGER, ..."
  static String get _salesColumnsV2 =>
      _salesColumnsAddedInV2.join(',\n        ');

  /// Runs when an existing database file has an older version than
  /// `_version` (the tablet had an older copy of the app). Each step changes
  /// the tables in place, so saved sales are kept.
  ///
  /// sqflite runs this inside a transaction: if any step fails, the database
  /// is left exactly as it was, still at the old version.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    final batch = db.batch();

    if (oldVersion < 2) {
      // `ALTER TABLE ... ADD COLUMN` adds an empty column to every existing
      // row without touching the data already there.
      for (final column in _salesColumnsAddedInV2) {
        batch.execute('ALTER TABLE sales ADD COLUMN $column');
      }
    }

    // Future versions go here, e.g. `if (oldVersion < 3) { ... }`. Keeping
    // them as separate `if`s (not `else if`) means a tablet that skipped
    // several app updates runs every step it missed, in order.

    await batch.commit(noResult: true);
  }

  // ---------- Menu ----------

  /// All menu items, in grid order.
  Future<List<MenuItem>> getMenuItems() async {
    final db = await _db;
    // db.query builds the SQL for us:
    //   SELECT * FROM menu_items ORDER BY sort_order, name
    final rows = await db.query('menu_items', orderBy: 'sort_order, name');
    return rows.map(MenuItem.fromMap).toList();
  }

  // ---------- Sales ----------

  /// Saves a sale and all its items. Returns the new sale's id (the order
  /// number).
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
        await txn.insert('sale_items', item.toMap(saleId: saleId));
      }
      return saleId;
    });
  }

  /// Loads one saved sale with its items, or `null` if there is no sale
  /// with that id. Phase 4 will use this to print a receipt.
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
    final items = itemRows.map(SaleItem.fromMap).toList();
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
