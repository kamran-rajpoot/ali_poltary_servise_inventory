import '../core/format.dart';
import '../db/database.dart';
import '../models/invoice.dart';
import 'app_state.dart';

class InvoiceService {
  /// Saves a sale in ONE transaction: invoice rows, stock reduction and the
  /// "Paid Now" payment. Outside items are saved on the invoice and in the
  /// customer's account, but their stock is not checked or reduced.
  /// If anything fails, nothing is saved.
  static Future<SaveResult> save({
    required int customerId,
    required String date,
    required String salesman,
    required String remarks,
    required List<InvoiceLineInput> lines,
    required double paid,
  }) async {
    final db = await AppDatabase.instance;
    late String invoiceNo;
    late double previous;
    late double total;

    await db.transaction((txn) async {
      // Balance of this customer BEFORE this invoice
      final r = await txn.rawQuery(
        '''
        SELECT c.opening_balance
          + COALESCE((SELECT SUM(amount) FROM sales WHERE customer_id = c.id), 0)
          - COALESCE((SELECT SUM(amount) FROM payments WHERE customer_id = c.id), 0) AS bal
        FROM customers c WHERE c.id = ?
      ''',
        [customerId],
      );
      previous = round2((r.first['bal'] as num).toDouble());

      invoiceNo = await AppDatabase.nextInvoiceNo(txn);

      var sum = 0.0;
      for (final l in lines) {
        final amount = round2(l.qty * l.rate);

        if (!l.isOutside) {
          // Reduce stock only if there is enough of it
          final changed = await txn.rawUpdate(
            'UPDATE products SET stock_qty = stock_qty - ? '
            'WHERE id = ? AND stock_qty >= ?',
            [l.qty, l.productId, l.qty],
          );
          if (changed == 0) throw InsufficientStockException(l.name);
        }

        await txn.insert('sales', {
          'invoice_no': invoiceNo,
          'date': date,
          'customer_id': customerId,
          'product_id': l.productId,
          'item_name': l.isOutside ? l.name : null,
          'is_outside': l.isOutside ? 1 : 0,
          'packing': l.packing,
          'qty': l.qty,
          'rate': l.rate,
          'amount': amount,
          'salesman': salesman,
          'remarks': remarks,
          'previous_balance': previous,
          'generated_by': '',
        });
        sum += amount;
      }
      total = round2(sum);

      if (paid > 0) {
        await txn.insert('payments', {
          'customer_id': customerId,
          'date': date,
          'amount': round2(paid),
          'invoice_no': invoiceNo,
          'note': 'Paid on invoice',
        });
      }
    });

    await refreshLowStock();

    // Stock products of this invoice that are now low
    final ids = lines
        .where((l) => !l.isOutside)
        .map((l) => l.productId!)
        .toSet()
        .toList();
    List<Map<String, Object?>> low = [];
    if (ids.isNotEmpty) {
      final marks = List.filled(ids.length, '?').join(',');
      low = await db.rawQuery(
        'SELECT id, name, category, packing, stock_qty, low_stock_limit '
        'FROM products WHERE id IN ($marks) AND stock_qty <= low_stock_limit',
        ids,
      );
    }

    return SaveResult(
      invoiceNo: invoiceNo,
      total: total,
      previousBalance: previous,
      paid: round2(paid),
      totalBalance: round2(previous + total - paid),
      lowItems: low,
    );
  }
}
