import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../core/format.dart';

class AppDatabase {
  static Database? _db;
  static String? _path;

  /// Full path of aps.db (needed for Backup and Restore).
  static Future<String> get path async {
    if (_path != null) return _path!;
    final dir = await getApplicationDocumentsDirectory();
    _path = p.join(dir.path, 'APS Inventory', 'aps.db');
    return _path!;
  }

  static Future<Database> get instance async {
    if (_db != null) return _db!;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    final dbPath = await path;
    await Directory(p.dirname(dbPath)).create(recursive: true);

    _db = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 5,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
        onOpen: (db) => db.rawQuery('PRAGMA journal_mode = WAL'),
      ),
    );
    return _db!;
  }

  static Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  // Schema changes: bump `version` above and add an `if (oldVersion < N)` block.
  // Never delete user data here.
  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _createUsers(db);
    }
    if (oldVersion < 3) {
      await _makeCustomerNamesUnique(db);
    }
    if (oldVersion < 4) {
      await _rebuildSalesForOutsideItems(db);
    }
    if (oldVersion < 5) {
      await _addSuppliers(db);
    }
  }

  static Future<void> _createUsers(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL UNIQUE COLLATE NOCASE,
        full_name TEXT NOT NULL DEFAULT '',
        password_hash TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'staff',
        active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT
      )''');
  }

  /// Version 3: customer names must be unique (ignoring capital/small letters).
  /// Old customers that share a name are kept and renamed "Name (2)", "Name (3)", ...
  static Future<void> _makeCustomerNamesUnique(DatabaseExecutor db) async {
    final rows = await db.query(
      'customers',
      columns: ['id', 'name'],
      orderBy: 'id',
    );
    final used = <String>{};
    for (final r in rows) {
      final id = r['id'] as int;
      final old = (r['name'] as String?) ?? '';
      var base = old.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (base.isEmpty) base = 'Customer $id';
      var name = base;
      var n = 2;
      while (used.contains(name.toLowerCase())) {
        name = '$base ($n)';
        n++;
      }
      used.add(name.toLowerCase());
      if (name != old) {
        await db.update(
          'customers',
          {'name': name},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    }
    await db.execute('DROP INDEX IF EXISTS idx_customers_name');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_customers_name_unique '
      'ON customers(name COLLATE NOCASE)',
    );
  }

  /// Version 4: invoice items that are not in stock ("outside items").
  /// product_id may now be empty; the item's own name is kept in item_name.
  static Future<void> _rebuildSalesForOutsideItems(DatabaseExecutor db) async {
    await db.execute('DROP TABLE IF EXISTS sales_new');
    await db.execute(_salesTableSql('sales_new'));
    await db.execute('''
      INSERT INTO sales_new
        (id, invoice_no, date, customer_id, product_id, packing, qty, rate,
         amount, salesman, remarks, previous_balance, generated_by)
      SELECT id, invoice_no, date, customer_id, product_id, packing, qty, rate,
             amount, salesman, remarks, previous_balance, generated_by
      FROM sales
    ''');
    await db.execute('DROP TABLE sales');
    await db.execute('ALTER TABLE sales_new RENAME TO sales');
    await _createSalesIndexes(db);
  }

  /// Version 5: suppliers and the payments made to them.
  /// Supplier names typed in old purchases become real suppliers.
  static Future<void> _addSuppliers(DatabaseExecutor db) async {
    await _createSupplierTables(db);
    await db.execute(
      'ALTER TABLE purchases ADD COLUMN supplier_id INTEGER REFERENCES suppliers(id)',
    );

    final rows = await db.query(
      'purchases',
      columns: ['id', 'supplier'],
      orderBy: 'id',
    );
    final ids = <String, int>{};
    for (final r in rows) {
      var name = ((r['supplier'] as String?) ?? '').trim().replaceAll(
        RegExp(r'\s+'),
        ' ',
      );
      if (name.isEmpty) name = 'Unknown Supplier';
      final key = name.toLowerCase();
      var sid = ids[key];
      if (sid == null) {
        sid = await db.insert('suppliers', {
          'name': name,
          'opening_balance': 0,
          'created_at': today(),
        });
        ids[key] = sid;
      }
      await db.update(
        'purchases',
        {'supplier_id': sid},
        where: 'id = ?',
        whereArgs: [r['id']],
      );
    }
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_purchases_supplier ON purchases(supplier_id, date)',
    );
  }

  static Future<void> _createSupplierTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS suppliers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        address TEXT,
        notes TEXT,
        opening_balance REAL NOT NULL DEFAULT 0,
        created_at TEXT
      )''');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_suppliers_name_unique '
      'ON suppliers(name COLLATE NOCASE)',
    );
    // Money (or goods) given to a supplier. method is 'cash' or 'goods'.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS supplier_payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        supplier_id INTEGER NOT NULL REFERENCES suppliers(id),
        date TEXT NOT NULL,
        method TEXT NOT NULL DEFAULT 'cash',
        amount REAL NOT NULL,
        product_id INTEGER REFERENCES products(id),
        qty REAL,
        rate REAL,
        note TEXT
      )''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_supplier_payments_supplier '
      'ON supplier_payments(supplier_id, date)',
    );
  }

  static String _salesTableSql(String name) =>
      '''
      CREATE TABLE $name (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_no TEXT NOT NULL,
        date TEXT NOT NULL,
        customer_id INTEGER NOT NULL REFERENCES customers(id),
        product_id INTEGER REFERENCES products(id),
        item_name TEXT,
        is_outside INTEGER NOT NULL DEFAULT 0,
        packing TEXT,
        qty REAL NOT NULL,
        rate REAL NOT NULL,
        amount REAL NOT NULL,
        salesman TEXT,
        remarks TEXT,
        previous_balance REAL NOT NULL DEFAULT 0,
        generated_by TEXT
      )''';

  static Future<void> _createSalesIndexes(DatabaseExecutor db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_sales_invoice ON sales(invoice_no)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_sales_customer ON sales(customer_id, date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_sales_product ON sales(product_id)',
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
    // 1. Store: all products
    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        category TEXT,
        packing TEXT,
        purchase_rate REAL NOT NULL DEFAULT 0,
        sale_rate REAL NOT NULL DEFAULT 0,
        stock_qty REAL NOT NULL DEFAULT 0,
        low_stock_limit REAL NOT NULL DEFAULT 0,
        expiry_date TEXT
      )''');

    // 2. Customers: all details (the name is unique)
    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        ref TEXT,
        phone TEXT,
        address TEXT,
        notes TEXT,
        opening_balance REAL NOT NULL DEFAULT 0,
        created_at TEXT
      )''');

    // 3. Suppliers and the payments made to them
    await _createSupplierTables(db);

    // 4. Purchases: one row per item bought from a supplier
    await db.execute('''
      CREATE TABLE purchases (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        supplier TEXT,
        supplier_id INTEGER REFERENCES suppliers(id),
        product_id INTEGER NOT NULL REFERENCES products(id),
        qty REAL NOT NULL,
        rate REAL NOT NULL,
        amount REAL NOT NULL,
        bill_no TEXT
      )''');

    // 5. Sales: one row per invoice item (stock item or outside item)
    await db.execute(_salesTableSql('sales'));

    // 6. Payments received from customers (also the "Paid Now" on an invoice)
    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL REFERENCES customers(id),
        date TEXT NOT NULL,
        amount REAL NOT NULL,
        invoice_no TEXT,
        note TEXT
      )''');

    // 7. Users (login)
    await _createUsers(db);

    // Indexes keep search and reports fast with thousands of rows
    await db.execute('CREATE INDEX idx_products_name ON products(name)');
    await db.execute(
      'CREATE UNIQUE INDEX idx_customers_name_unique ON customers(name COLLATE NOCASE)',
    );
    await db.execute(
      'CREATE INDEX idx_purchases_product ON purchases(product_id, date)',
    );
    await db.execute(
      'CREATE INDEX idx_purchases_supplier ON purchases(supplier_id, date)',
    );
    await _createSalesIndexes(db);
    await db.execute(
      'CREATE INDEX idx_payments_customer ON payments(customer_id, date)',
    );
  }

  /// Items at or below their low-stock limit.
  static Future<List<Map<String, Object?>>> lowStockProducts() async {
    final db = await instance;
    return db.rawQuery('''
      SELECT id, name, category, packing, stock_qty, low_stock_limit
      FROM products
      WHERE stock_qty <= low_stock_limit
      ORDER BY stock_qty ASC
    ''');
  }

  /// Ledger numbers: debit = opening + sales, credit = payments.
  static Future<Map<String, double>> customerTotals(int customerId) async {
    final db = await instance;
    final r = await db.rawQuery(
      '''
      SELECT
        c.opening_balance + COALESCE((SELECT SUM(amount) FROM sales WHERE customer_id = c.id), 0) AS debit,
        COALESCE((SELECT SUM(amount) FROM payments WHERE customer_id = c.id), 0) AS credit
      FROM customers c WHERE c.id = ?
    ''',
      [customerId],
    );
    final debit = (r.first['debit'] as num).toDouble();
    final credit = (r.first['credit'] as num).toDouble();
    return {'debit': debit, 'credit': credit, 'balance': debit - credit};
  }

  /// Next invoice number: 0001, 0002, ...
  static Future<String> nextInvoiceNo(DatabaseExecutor db) async {
    final r = await db.rawQuery(
      'SELECT MAX(CAST(invoice_no AS INTEGER)) AS m FROM sales',
    );
    final last = (r.first['m'] as num?)?.toInt() ?? 0;
    return (last + 1).toString().padLeft(4, '0');
  }
}
