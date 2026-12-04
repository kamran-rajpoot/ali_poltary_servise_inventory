import '../core/format.dart';
import '../db/database.dart';
import 'app_state.dart';

class DashboardData {
  final double todaySales;
  final int invoicesToday;
  final double totalBalance;
  final List<Map<String, Object?>> lowItems;
  final List<Map<String, Object?>> recentInvoices;
  const DashboardData({
    required this.todaySales,
    required this.invoicesToday,
    required this.totalBalance,
    required this.lowItems,
    required this.recentInvoices,
  });
}

class DashboardService {
  static Future<DashboardData> load() async {
    final db = await AppDatabase.instance;

    final s = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) AS total, '
      'COUNT(DISTINCT invoice_no) AS n FROM sales WHERE date = ?',
      [today()],
    );

    // All customers together: opening balances + sales - payments
    final b = await db.rawQuery('''
      SELECT (SELECT COALESCE(SUM(opening_balance), 0) FROM customers)
           + (SELECT COALESCE(SUM(amount), 0) FROM sales)
           - (SELECT COALESCE(SUM(amount), 0) FROM payments) AS bal
    ''');

    final low = await AppDatabase.lowStockProducts();
    lowStockCount.value = low.length;

    final recent = await db.rawQuery('''
      SELECT s.invoice_no, s.date, c.name AS customer_name,
             SUM(s.amount) AS total
      FROM sales s
      JOIN customers c ON c.id = s.customer_id
      GROUP BY s.invoice_no
      ORDER BY MAX(s.id) DESC
      LIMIT 6
    ''');

    return DashboardData(
      todaySales: round2((s.first['total'] as num).toDouble()),
      invoicesToday: (s.first['n'] as num).toInt(),
      totalBalance: round2((b.first['bal'] as num).toDouble()),
      lowItems: low,
      recentInvoices: recent,
    );
  }
}
