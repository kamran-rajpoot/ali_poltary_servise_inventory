import '../core/format.dart';
import '../db/database.dart';
import '../models/customer.dart';

class _Raw {
  final String date;
  final int
  kind; // 0 = purchase, 1 = payment (a purchase comes before a payment on the same day)
  final int id;
  final String invoiceNo;
  final double amount;
  final String note;
  const _Raw(
    this.date,
    this.kind,
    this.id,
    this.invoiceNo,
    this.amount,
    this.note,
  );
}

class CustomerService {
  /// Trims the name and turns several spaces into one.
  static String cleanName(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// True when another customer already has this name (capital/small letters do not matter).
  static Future<bool> nameExists(String name, {int? excludeId}) async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM customers WHERE name = ? COLLATE NOCASE AND id != ?',
      [cleanName(name), excludeId ?? -1],
    );
    return (r.first['c'] as num) > 0;
  }

  /// Search by name, ref or phone. Debit = opening + sales, Credit = payments.
  static Future<List<CustomerRow>> search(String q, {int limit = 50}) async {
    final db = await AppDatabase.instance;
    final like = '%${q.trim()}%';
    final rows = await db.rawQuery(
      '''
      SELECT c.*,
             c.opening_balance + COALESCE(s.total, 0) AS debit,
             COALESCE(p.total, 0) AS credit
      FROM customers c
      LEFT JOIN (SELECT customer_id, SUM(amount) AS total FROM sales GROUP BY customer_id) s
             ON s.customer_id = c.id
      LEFT JOIN (SELECT customer_id, SUM(amount) AS total FROM payments GROUP BY customer_id) p
             ON p.customer_id = c.id
      WHERE c.name LIKE ? OR c.ref LIKE ? OR c.phone LIKE ?
      ORDER BY c.name COLLATE NOCASE
      LIMIT ?
    ''',
      [like, like, like, limit],
    );
    return rows
        .map(
          (m) => CustomerRow(
            Customer.fromMap(m),
            (m['debit'] as num).toDouble(),
            (m['credit'] as num).toDouble(),
          ),
        )
        .toList();
  }

  static Future<int> count() async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery('SELECT COUNT(*) AS c FROM customers');
    return (r.first['c'] as num).toInt();
  }

  static Future<Customer> get(int id) async {
    final db = await AppDatabase.instance;
    final r = await db.query('customers', where: 'id = ?', whereArgs: [id]);
    return Customer.fromMap(r.first);
  }

  /// Next customer ref: C-001, C-002, ...
  static Future<String> nextRef() async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery(
      "SELECT MAX(CAST(SUBSTR(ref, 3) AS INTEGER)) AS m FROM customers WHERE ref LIKE 'C-%'",
    );
    final last = (r.first['m'] as num?)?.toInt() ?? 0;
    return 'C-${(last + 1).toString().padLeft(3, '0')}';
  }

  static Future<bool> refExists(String ref, {int? excludeId}) async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM customers WHERE LOWER(ref) = LOWER(?) AND id != ?',
      [ref.trim(), excludeId ?? -1],
    );
    return (r.first['c'] as num) > 0;
  }

  static Future<int> add(Customer c) async {
    final db = await AppDatabase.instance;
    return db.insert('customers', c.toMap());
  }

  static Future<void> update(Customer c) async {
    final db = await AppDatabase.instance;
    await db.update('customers', c.toMap(), where: 'id = ?', whereArgs: [c.id]);
  }

  static Future<void> addPayment(
    int customerId,
    String date,
    double amount,
    String note,
  ) async {
    final db = await AppDatabase.instance;
    await db.insert('payments', {
      'customer_id': customerId,
      'date': date,
      'amount': round2(amount),
      'invoice_no': null,
      'note': note,
    });
  }

  /// Ledger lines (oldest first) with a running balance.
  /// A purchase line also lists the items, outside items are marked "(outside)".
  static Future<List<LedgerEntry>> ledger(int customerId) async {
    final db = await AppDatabase.instance;
    final c = await get(customerId);

    final sales = await db.rawQuery(
      '''
      SELECT invoice_no, date, SUM(amount) AS total, MIN(id) AS first_id
      FROM sales WHERE customer_id = ?
      GROUP BY invoice_no, date
    ''',
      [customerId],
    );
    final pays = await db.query(
      'payments',
      where: 'customer_id = ?',
      whereArgs: [customerId],
    );

    // Item names for each invoice of this customer
    final lines = await db.rawQuery(
      '''
      SELECT s.invoice_no AS invoice_no, s.qty AS qty, s.is_outside AS is_outside,
             COALESCE(p.name, s.item_name, 'Item') AS name
      FROM sales s
      LEFT JOIN products p ON p.id = s.product_id
      WHERE s.customer_id = ?
      ORDER BY s.id
    ''',
      [customerId],
    );
    final items = <String, List<String>>{};
    for (final r in lines) {
      final tag = (r['is_outside'] as num) == 1 ? ' (outside)' : '';
      items
          .putIfAbsent(r['invoice_no'] as String, () => [])
          .add('${r['name']}$tag x${qty(r['qty'] as num)}');
    }

    final raw = <_Raw>[
      for (final s in sales)
        _Raw(
          s['date'] as String,
          0,
          (s['first_id'] as num).toInt(),
          s['invoice_no'] as String,
          (s['total'] as num).toDouble(),
          '',
        ),
      for (final p in pays)
        _Raw(
          p['date'] as String,
          1,
          p['id'] as int,
          (p['invoice_no'] as String?) ?? '',
          (p['amount'] as num).toDouble(),
          (p['note'] as String?) ?? '',
        ),
    ];
    raw.sort((a, b) {
      final d = a.date.compareTo(b.date);
      if (d != 0) return d;
      final k = a.kind.compareTo(b.kind);
      return k != 0 ? k : a.id.compareTo(b.id);
    });

    final out = <LedgerEntry>[];
    var bal = c.openingBalance;
    if (c.openingBalance != 0) {
      out.add(
        LedgerEntry(
          date: c.createdAt ?? '',
          description: 'Opening balance',
          balance: bal,
        ),
      );
    }
    for (final r in raw) {
      if (r.kind == 0) {
        bal += r.amount;
        final list = items[r.invoiceNo];
        out.add(
          LedgerEntry(
            date: r.date,
            description: (list == null || list.isEmpty)
                ? 'Purchase'
                : 'Purchase: ${list.join(', ')}',
            invoiceNo: r.invoiceNo,
            purchased: r.amount,
            balance: bal,
          ),
        );
      } else {
        bal -= r.amount;
        var d = 'Payment';
        if (r.invoiceNo.isNotEmpty) d += ' (Invoice ${r.invoiceNo})';
        if (r.note.isNotEmpty) d += ' - ${r.note}';
        out.add(
          LedgerEntry(
            date: r.date,
            description: d,
            invoiceNo: r.invoiceNo,
            paid: r.amount,
            balance: bal,
          ),
        );
      }
    }
    return out;
  }
}
