import '../core/format.dart';
import '../db/database.dart';

class TopCustomer {
  final String name;
  final String ref;
  final int invoices;
  final double amount;
  const TopCustomer(this.name, this.ref, this.invoices, this.amount);
}

class TopProduct {
  final String name;
  final String packing;
  final double qty;
  final double amount;
  const TopProduct(this.name, this.packing, this.qty, this.amount);
}

class MonthlyReport {
  final String month; // yyyy-MM
  final int daysInMonth;
  final double totalSales;
  final int invoices;
  final double payments;
  final List<double> weekly; // 4 or 5 weeks
  final List<TopCustomer> topCustomers;
  final List<TopProduct> topProducts;
  const MonthlyReport({
    required this.month,
    required this.daysInMonth,
    required this.totalSales,
    required this.invoices,
    required this.payments,
    required this.weekly,
    required this.topCustomers,
    required this.topProducts,
  });

  /// Sales made on credit this month (sales minus payments received).
  double get balanceAdded => round2(totalSales - payments);

  /// "1-7", "8-14", "15-21", "22-28", "29-31"
  String weekLabel(int i) {
    final from = i * 7 + 1;
    final to = (i == 4 || from + 6 > daysInMonth) ? daysInMonth : from + 6;
    return '$from-$to';
  }
}

class ReportService {
  /// Months that have sales or payments (yyyy-MM), newest first.
  static Future<List<String>> months() async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery('''
      SELECT DISTINCT m FROM (
        SELECT substr(date, 1, 7) AS m FROM sales
        UNION
        SELECT substr(date, 1, 7) AS m FROM payments
      ) ORDER BY m DESC
    ''');
    return [for (final x in r) x['m'] as String];
  }

  static Future<MonthlyReport> load(String month) async {
    final db = await AppDatabase.instance;
    final y = int.parse(month.substring(0, 4));
    final m = int.parse(month.substring(5, 7));
    final days = DateTime(y, m + 1, 0).day;

    final s = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) AS t, COUNT(DISTINCT invoice_no) AS n '
      'FROM sales WHERE substr(date, 1, 7) = ?',
      [month],
    );
    final p = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) AS t FROM payments '
      'WHERE substr(date, 1, 7) = ?',
      [month],
    );

    final weeksCount = days > 28 ? 5 : 4;
    final weekly = List<double>.filled(weeksCount, 0);
    final w = await db.rawQuery(
      '''
      SELECT (CAST(substr(date, 9, 2) AS INTEGER) - 1) / 7 AS w,
             SUM(amount) AS t
      FROM sales WHERE substr(date, 1, 7) = ?
      GROUP BY w
    ''',
      [month],
    );
    for (final row in w) {
      final i = (row['w'] as num).toInt();
      if (i >= 0 && i < weeksCount) {
        weekly[i] = round2((row['t'] as num).toDouble());
      }
    }

    final tc = await db.rawQuery(
      '''
      SELECT c.name AS name, c.ref AS ref,
             COUNT(DISTINCT s.invoice_no) AS n, SUM(s.amount) AS t
      FROM sales s JOIN customers c ON c.id = s.customer_id
      WHERE substr(s.date, 1, 7) = ?
      GROUP BY c.id ORDER BY t DESC LIMIT 5
    ''',
      [month],
    );

    // Stock products are grouped by product, outside items by their name
    final tp = await db.rawQuery(
      '''
      SELECT CASE WHEN s.product_id IS NULL
                  THEN COALESCE(s.item_name, 'Item') || ' (outside)'
                  ELSE p.name END AS name,
             COALESCE(p.packing, s.packing, '') AS packing,
             SUM(s.qty) AS q, SUM(s.amount) AS t
      FROM sales s
      LEFT JOIN products p ON p.id = s.product_id
      WHERE substr(s.date, 1, 7) = ?
      GROUP BY COALESCE(CAST(s.product_id AS TEXT), 'o:' || LOWER(TRIM(COALESCE(s.item_name, ''))))
      ORDER BY t DESC LIMIT 5
    ''',
      [month],
    );

    return MonthlyReport(
      month: month,
      daysInMonth: days,
      totalSales: round2((s.first['t'] as num).toDouble()),
      invoices: (s.first['n'] as num).toInt(),
      payments: round2((p.first['t'] as num).toDouble()),
      weekly: weekly,
      topCustomers: [
        for (final r in tc)
          TopCustomer(
            r['name'] as String,
            (r['ref'] as String?) ?? '',
            (r['n'] as num).toInt(),
            (r['t'] as num).toDouble(),
          ),
      ],
      topProducts: [
        for (final r in tp)
          TopProduct(
            r['name'] as String,
            (r['packing'] as String?) ?? '',
            (r['q'] as num).toDouble(),
            (r['t'] as num).toDouble(),
          ),
      ],
    );
  }
}
