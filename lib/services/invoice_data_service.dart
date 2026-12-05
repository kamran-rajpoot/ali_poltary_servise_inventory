import '../core/format.dart';
import '../db/database.dart';
import '../models/invoice_data.dart';

class InvoiceDataService {
  /// Loads a saved invoice. Reprinting always shows the same numbers,
  /// because Previous Balance was saved with the invoice rows.
  static Future<InvoiceData?> load(String invoiceNo) async {
    final db = await AppDatabase.instance;
    final rows = await db.rawQuery(
      '''
      SELECT s.*,
             COALESCE(p.name, s.item_name, 'Item') AS product_name,
             c.name AS customer_name,
             c.address AS customer_address,
             c.phone AS customer_phone
      FROM sales s
      LEFT JOIN products p ON p.id = s.product_id
      JOIN customers c ON c.id = s.customer_id
      WHERE s.invoice_no = ?
      ORDER BY s.id
    ''',
      [invoiceNo],
    );
    if (rows.isEmpty) return null;

    final first = rows.first;
    final items = [
      for (final r in rows)
        InvoiceItemData(
          name: r['product_name'] as String,
          packing: (r['packing'] as String?) ?? '',
          qty: (r['qty'] as num).toDouble(),
          rate: (r['rate'] as num).toDouble(),
          amount: (r['amount'] as num).toDouble(),
        ),
    ];
    final total = round2(items.fold(0.0, (s, i) => s + i.amount));

    final pay = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) AS t FROM payments '
      'WHERE invoice_no = ? AND customer_id = ?',
      [invoiceNo, first['customer_id']],
    );
    final paid = round2((pay.first['t'] as num).toDouble());
    final previous = round2((first['previous_balance'] as num).toDouble());

    return InvoiceData(
      invoiceNo: invoiceNo,
      date: first['date'] as String,
      customerName: first['customer_name'] as String,
      customerAddress: (first['customer_address'] as String?) ?? '',
      customerPhone: (first['customer_phone'] as String?) ?? '',
      salesman: (first['salesman'] as String?) ?? '',
      remarks: (first['remarks'] as String?) ?? '',
      items: items,
      total: total,
      previousBalance: previous,
      paid: paid,
      totalBalance: round2(previous + total - paid),
    );
  }
}
