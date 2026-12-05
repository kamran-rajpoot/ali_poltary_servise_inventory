import '../core/format.dart';
import '../db/database.dart';
import '../models/purchase.dart';
import 'app_state.dart';
import 'supplier_service.dart';

class PurchaseService {
  /// WHERE clause for the month filter (yyyy-MM, null = all) and the search text.
  static (String, List<Object?>) _filter(String? month, String q) {
    final where = <String>[];
    final args = <Object?>[];
    if (month != null) {
      where.add('substr(pu.date, 1, 7) = ?');
      args.add(month);
    }
    final t = q.trim();
    if (t.isNotEmpty) {
      where.add(
        '(p.name LIKE ? OR su.name LIKE ? OR pu.supplier LIKE ? OR pu.bill_no LIKE ?)',
      );
      final like = '%$t%';
      args.addAll([like, like, like, like]);
    }
    return (where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}', args);
  }

  static Future<List<PurchaseRow>> list({
    String? month,
    String q = '',
    int limit = 200,
  }) async {
    final db = await AppDatabase.instance;
    final f = _filter(month, q);
    final rows = await db.rawQuery(
      '''
      SELECT pu.id, pu.date, pu.product_id, pu.qty, pu.rate, pu.amount, pu.bill_no,
             COALESCE(su.name, pu.supplier, '') AS supplier,
             p.name AS product_name, p.packing AS packing
      FROM purchases pu
      JOIN products p ON p.id = pu.product_id
      LEFT JOIN suppliers su ON su.id = pu.supplier_id
      ${f.$1}
      ORDER BY pu.date DESC, pu.id DESC
      LIMIT ?
    ''',
      [...f.$2, limit],
    );
    return rows.map(PurchaseRow.fromMap).toList();
  }

  static Future<PurchaseStats> stats({String? month, String q = ''}) async {
    final db = await AppDatabase.instance;
    final f = _filter(month, q);
    final r = await db.rawQuery('''
      SELECT COALESCE(SUM(pu.amount), 0) AS total,
             COUNT(*) AS entries,
             COUNT(DISTINCT COALESCE(CAST(pu.supplier_id AS TEXT), LOWER(pu.supplier))) AS suppliers
      FROM purchases pu
      JOIN products p ON p.id = pu.product_id
      LEFT JOIN suppliers su ON su.id = pu.supplier_id
      ${f.$1}
    ''', f.$2);
    return PurchaseStats(
      (r.first['total'] as num).toDouble(),
      (r.first['entries'] as num).toInt(),
      (r.first['suppliers'] as num).toInt(),
    );
  }

  /// Months that have purchases, newest first (yyyy-MM).
  static Future<List<String>> months() async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery(
      'SELECT DISTINCT substr(date, 1, 7) AS m FROM purchases ORDER BY m DESC',
    );
    return [for (final x in r) x['m'] as String];
  }

  /// Supplier names used before (for the suggestion list).
  static Future<List<String>> suppliers(String q) => SupplierService.suggest(q);

  /// Saves one purchase and adds its quantity to the product stock (one transaction).
  /// The supplier is created automatically when the name is new.
  static Future<void> add({
    required String date,
    required String supplier,
    required int productId,
    required double qty,
    required double rate,
    required String billNo,
  }) async {
    final db = await AppDatabase.instance;
    await db.transaction((txn) async {
      final supplierId = await SupplierService.findOrCreate(txn, supplier);
      await txn.insert('purchases', {
        'date': date,
        'supplier': SupplierService.cleanName(supplier),
        'supplier_id': supplierId,
        'product_id': productId,
        'qty': qty,
        'rate': rate,
        'amount': round2(qty * rate),
        'bill_no': billNo,
      });
      final n = await txn.rawUpdate(
        'UPDATE products SET stock_qty = stock_qty + ?, purchase_rate = ? WHERE id = ?',
        [qty, rate, productId],
      );
      if (n == 0) throw Exception('Product not found');
    });
    await refreshLowStock();
  }
}
