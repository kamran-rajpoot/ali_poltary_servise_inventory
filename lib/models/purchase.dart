class PurchaseRow {
  final int id;
  final String date;
  final String supplier;
  final String productName;
  final String packing;
  final double qty;
  final double rate;
  final double amount;
  final String billNo;
  const PurchaseRow({
    required this.id,
    required this.date,
    required this.supplier,
    required this.productName,
    required this.packing,
    required this.qty,
    required this.rate,
    required this.amount,
    required this.billNo,
  });

  factory PurchaseRow.fromMap(Map<String, Object?> m) => PurchaseRow(
    id: m['id'] as int,
    date: m['date'] as String,
    supplier: (m['supplier'] as String?) ?? '',
    productName: m['product_name'] as String,
    packing: (m['packing'] as String?) ?? '',
    qty: (m['qty'] as num).toDouble(),
    rate: (m['rate'] as num).toDouble(),
    amount: (m['amount'] as num).toDouble(),
    billNo: (m['bill_no'] as String?) ?? '',
  );
}

class PurchaseStats {
  final double total;
  final int entries;
  final int suppliers;
  const PurchaseStats(this.total, this.entries, this.suppliers);
}
