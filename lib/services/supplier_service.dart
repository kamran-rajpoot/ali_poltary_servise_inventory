import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../core/format.dart';
import '../db/database.dart';
import '../models/invoice.dart';
import '../models/supplier.dart';
import 'app_state.dart';

class _Raw {
  final String date;
  final int
  kind; // 0 = purchase, 1 = payment (a purchase comes before a payment on the same day)
  final int id;
  final String description;
  final String billNo;
  final double? qty;
  final double? rate;
  final double amount;
  const _Raw({
    required this.date,
    required this.kind,
    required this.id,
    required this.description,
    this.billNo = '',
    this.qty,
    this.rate,
    required this.amount,
  });
}

class SupplierService {
  /// Trims the name and turns several spaces into one.
  static String cleanName(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ');

  static Future<bool> nameExists(String name, {int? excludeId}) async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM suppliers WHERE name = ? COLLATE NOCASE AND id != ?',
      [cleanName(name), excludeId ?? -1],
    );
    return (r.first['c'] as num) > 0;
  }

  /// Returns the id of the supplier with this name, creating it when it is new.
  /// Works inside a transaction (used when a purchase is saved).
  static Future<int> findOrCreate(DatabaseExecutor db, String rawName) async {
    final name = cleanName(rawName);
    final r = await db.rawQuery(
      'SELECT id FROM suppliers WHERE name = ? COLLATE NOCASE',
      [name],
    );
    if (r.isNotEmpty) return (r.first['id'] as num).toInt();
    return db.insert('suppliers', {
      'name': name,
      'opening_balance': 0,
      'created_at': today(),
    });
  }

  /// Supplier names for the suggestion list.
  static Future<List<String>> suggest(String q) async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery(
      'SELECT name FROM suppliers WHERE name LIKE ? '
      'ORDER BY name COLLATE NOCASE LIMIT 10',
      ['%${q.trim()}%'],
    );
    return [for (final x in r) x['name'] as String];
  }

  /// Search by name or phone. Purchased = opening + purchases, Paid = payments.
  static Future<List<SupplierRow>> search(String q, {int limit = 50}) async {
    final db = await AppDatabase.instance;
    final like = '%${q.trim()}%';
    final rows = await db.rawQuery(
      '''
      SELECT s.*,
             s.opening_balance + COALESCE(pu.total, 0) AS purchased,
             COALESCE(pay.total, 0) AS paid
      FROM suppliers s
      LEFT JOIN (SELECT supplier_id, SUM(amount) AS total FROM purchases GROUP BY supplier_id) pu
             ON pu.supplier_id = s.id
      LEFT JOIN (SELECT supplier_id, SUM(amount) AS total FROM supplier_payments GROUP BY supplier_id) pay
             ON pay.supplier_id = s.id
      WHERE s.name LIKE ? OR s.phone LIKE ?
      ORDER BY s.name COLLATE NOCASE
      LIMIT ?
    ''',
      [like, like, limit],
    );
    return rows
        .map(
          (m) => SupplierRow(
            Supplier.fromMap(m),
            (m['purchased'] as num).toDouble(),
            (m['paid'] as num).toDouble(),
          ),
        )
        .toList();
  }

  static Future<int> count() async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery('SELECT COUNT(*) AS c FROM suppliers');
    return (r.first['c'] as num).toInt();
  }

  static Future<Supplier> get(int id) async {
    final db = await AppDatabase.instance;
    final r = await db.query('suppliers', where: 'id = ?', whereArgs: [id]);
    return Supplier.fromMap(r.first);
  }

  static Future<int> add(Supplier s) async {
    final db = await AppDatabase.instance;
    return db.insert('suppliers', s.toMap());
  }

  static Future<void> update(Supplier s) async {
    final db = await AppDatabase.instance;
    await db.update('suppliers', s.toMap(), where: 'id = ?', whereArgs: [s.id]);
    // keep the name typed on the purchase rows the same
    await db.update(
      'purchases',
      {'supplier': s.name},
      where: 'supplier_id = ?',
      whereArgs: [s.id],
    );
  }

  static Future<SupplierTotals> totals(int id) async {
    final db = await AppDatabase.instance;
    final s = await get(id);
    final p = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) AS t FROM purchases WHERE supplier_id = ?',
      [id],
    );
    final q = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) AS t FROM supplier_payments WHERE supplier_id = ?',
      [id],
    );
    return SupplierTotals(
      opening: s.openingBalance,
      purchases: round2((p.first['t'] as num).toDouble()),
      paid: round2((q.first['t'] as num).toDouble()),
    );
  }

  // ---------- payments ----------

  static Future<void> addCashPayment({
    required int supplierId,
    required String date,
    required double amount,
    required String note,
  }) async {
    final db = await AppDatabase.instance;
    await db.insert('supplier_payments', {
      'supplier_id': supplierId,
      'date': date,
      'method': 'cash',
      'amount': round2(amount),
      'note': note,
    });
  }

  /// Payment with our own product. The stock goes down and the value
  /// (qty x rate) is taken off what we owe. Everything is one transaction.
  static Future<void> addGoodsPayment({
    required int supplierId,
    required String date,
    required int productId,
    required String productName,
    required double qty,
    required double rate,
    required String note,
  }) async {
    final db = await AppDatabase.instance;
    await db.transaction((txn) async {
      final n = await txn.rawUpdate(
        'UPDATE products SET stock_qty = stock_qty - ? '
        'WHERE id = ? AND stock_qty >= ?',
        [qty, productId, qty],
      );
      if (n == 0) throw InsufficientStockException(productName);
      await txn.insert('supplier_payments', {
        'supplier_id': supplierId,
        'date': date,
        'method': 'goods',
        'amount': round2(qty * rate),
        'product_id': productId,
        'qty': qty,
        'rate': rate,
        'note': note,
      });
    });
    await refreshLowStock();
  }

  // ---------- ledger and statement ----------

  static String _productText(String name, String packing) =>
      packing.trim().isEmpty ? name : '$name ($packing)';

  static _Raw _paymentRaw(Map<String, Object?> p) {
    final note = ((p['note'] as String?) ?? '').trim();
    final isGoods = (p['method'] as String?) == 'goods';
    final product = _productText(
      (p['product_name'] as String?) ?? 'Item',
      (p['packing'] as String?) ?? '',
    );
    var d = isGoods ? 'Payment in goods: $product' : 'Payment (cash)';
    if (note.isNotEmpty) d += ' - $note';
    return _Raw(
      date: p['date'] as String,
      kind: 1,
      id: (p['id'] as num).toInt(),
      description: d,
      qty: isGoods ? (p['qty'] as num?)?.toDouble() : null,
      rate: isGoods ? (p['rate'] as num?)?.toDouble() : null,
      amount: (p['amount'] as num).toDouble(),
    );
  }

  /// Ledger lines (oldest first) with a running balance (what we owe).
  /// Every purchased item and every payment is its own line.
  static Future<List<SupplierLine>> ledger(int supplierId) async {
    final db = await AppDatabase.instance;
    final s = await get(supplierId);

    final buys = await db.rawQuery(
      '''
      SELECT pu.id AS id, pu.date AS date, pu.qty AS qty, pu.rate AS rate,
             pu.amount AS amount, COALESCE(pu.bill_no, '') AS bill_no,
             p.name AS product_name, COALESCE(p.packing, '') AS packing
      FROM purchases pu
      JOIN products p ON p.id = pu.product_id
      WHERE pu.supplier_id = ?
    ''',
      [supplierId],
    );

    final pays = await db.rawQuery(
      '''
      SELECT sp.*, p.name AS product_name, COALESCE(p.packing, '') AS packing
      FROM supplier_payments sp
      LEFT JOIN products p ON p.id = sp.product_id
      WHERE sp.supplier_id = ?
    ''',
      [supplierId],
    );

    final raw = <_Raw>[
      for (final r in buys)
        _Raw(
          date: r['date'] as String,
          kind: 0,
          id: (r['id'] as num).toInt(),
          description: _productText(
            r['product_name'] as String,
            r['packing'] as String,
          ),
          billNo: r['bill_no'] as String,
          qty: (r['qty'] as num).toDouble(),
          rate: (r['rate'] as num).toDouble(),
          amount: (r['amount'] as num).toDouble(),
        ),
      for (final p in pays) _paymentRaw(p),
    ];
    raw.sort((a, b) {
      final d = a.date.compareTo(b.date);
      if (d != 0) return d;
      final k = a.kind.compareTo(b.kind);
      return k != 0 ? k : a.id.compareTo(b.id);
    });

    final out = <SupplierLine>[];
    var bal = s.openingBalance;
    if (s.openingBalance != 0) {
      out.add(
        SupplierLine(
          date: s.createdAt ?? '',
          description: 'Opening balance',
          balance: bal,
        ),
      );
    }
    for (final r in raw) {
      if (r.kind == 0) {
        bal = round2(bal + r.amount);
        out.add(
          SupplierLine(
            date: r.date,
            description: r.description,
            billNo: r.billNo,
            qty: r.qty,
            rate: r.rate,
            purchased: r.amount,
            balance: bal,
          ),
        );
      } else {
        bal = round2(bal - r.amount);
        out.add(
          SupplierLine(
            date: r.date,
            description: r.description,
            qty: r.qty,
            rate: r.rate,
            paid: r.amount,
            balance: bal,
          ),
        );
      }
    }
    return out;
  }

  /// Statement of [supplierId] from [from] to [to] (both yyyy-MM-dd, both days included).
  static Future<SupplierStatementData> statement(
    int supplierId,
    String from,
    String to,
  ) async {
    final db = await AppDatabase.instance;
    final s = await get(supplierId);
    final all = await ledger(supplierId);

    // The opening-balance line is shown as "Balance brought forward" instead
    final rows = all.where((e) => e.description != 'Opening balance').toList();
    final before = rows.where((e) => e.date.compareTo(from) < 0).toList();
    final inside = rows
        .where((e) => e.date.compareTo(from) >= 0 && e.date.compareTo(to) <= 0)
        .toList();

    final brought = before.isEmpty ? s.openingBalance : before.last.balance;
    final purchased = round2(inside.fold(0.0, (a, e) => a + e.purchased));
    final paid = round2(inside.fold(0.0, (a, e) => a + e.paid));

    // Cash and goods payments of the period, shown separately
    final m = await db.rawQuery(
      '''
      SELECT method, COALESCE(SUM(amount), 0) AS t
      FROM supplier_payments
      WHERE supplier_id = ? AND date >= ? AND date <= ?
      GROUP BY method
    ''',
      [supplierId, from, to],
    );
    var cash = 0.0;
    var goods = 0.0;
    for (final r in m) {
      final t = (r['t'] as num).toDouble();
      if ((r['method'] as String) == 'goods') {
        goods = t;
      } else {
        cash = t;
      }
    }

    return SupplierStatementData(
      supplier: s,
      from: from,
      to: to,
      broughtForward: round2(brought),
      entries: inside,
      totalPurchased: purchased,
      totalPaid: paid,
      paidCash: round2(cash),
      paidGoods: round2(goods),
      closingBalance: round2(brought + purchased - paid),
      currentBalance: round2(
        rows.isEmpty ? s.openingBalance : rows.last.balance,
      ),
    );
  }
}
