import '../core/format.dart';
import '../models/statement.dart';
import 'customer_service.dart';

class StatementService {
  /// Builds the statement of [customerId] from [from] to [to] (both yyyy-MM-dd,
  /// both days included).
  static Future<StatementData> build(
    int customerId,
    String from,
    String to,
  ) async {
    final c = await CustomerService.get(customerId);
    final all = await CustomerService.ledger(customerId);

    // The opening-balance line is shown as "Balance brought forward" instead
    final rows = all.where((e) => e.description != 'Opening balance').toList();

    final before = rows.where((e) => e.date.compareTo(from) < 0).toList();
    final inside = rows
        .where((e) => e.date.compareTo(from) >= 0 && e.date.compareTo(to) <= 0)
        .toList();

    // Balance just before the first day of the range
    final brought = before.isEmpty ? c.openingBalance : before.last.balance;
    final purchased = round2(inside.fold(0.0, (s, e) => s + e.purchased));
    final paid = round2(inside.fold(0.0, (s, e) => s + e.paid));

    return StatementData(
      customer: c,
      from: from,
      to: to,
      broughtForward: round2(brought),
      entries: inside,
      totalPurchased: purchased,
      totalPaid: paid,
      closingBalance: round2(brought + purchased - paid),
      currentBalance: round2(
        rows.isEmpty ? c.openingBalance : rows.last.balance,
      ),
    );
  }
}
