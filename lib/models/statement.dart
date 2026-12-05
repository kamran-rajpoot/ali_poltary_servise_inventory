import 'customer.dart';

/// Everything needed to print a customer's statement for a date range.
class StatementData {
  final Customer customer;
  final String from; // yyyy-MM-dd
  final String to; // yyyy-MM-dd
  final double broughtForward; // balance before the first day
  final List<LedgerEntry> entries; // lines inside the date range
  final double totalPurchased;
  final double totalPaid;
  final double closingBalance; // balance at the end of the last day
  final double currentBalance; // balance today (all dates)

  const StatementData({
    required this.customer,
    required this.from,
    required this.to,
    required this.broughtForward,
    required this.entries,
    required this.totalPurchased,
    required this.totalPaid,
    required this.closingBalance,
    required this.currentBalance,
  });
}
