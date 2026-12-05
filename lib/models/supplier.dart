class Supplier {
  final int? id;
  final String name;
  final String phone;
  final String address;
  final String notes;
  final double
  openingBalance; // what you already owed before using the software
  final String? createdAt;

  const Supplier({
    this.id,
    required this.name,
    this.phone = '',
    this.address = '',
    this.notes = '',
    this.openingBalance = 0,
    this.createdAt,
  });

  factory Supplier.fromMap(Map<String, Object?> m) => Supplier(
    id: m['id'] as int?,
    name: m['name'] as String,
    phone: (m['phone'] as String?) ?? '',
    address: (m['address'] as String?) ?? '',
    notes: (m['notes'] as String?) ?? '',
    openingBalance: (m['opening_balance'] as num).toDouble(),
    createdAt: m['created_at'] as String?,
  );

  Map<String, Object?> toMap() => {
    'name': name,
    'phone': phone,
    'address': address,
    'notes': notes,
    'opening_balance': openingBalance,
    'created_at': createdAt,
  };
}

/// A supplier with totals, used by the Suppliers list.
/// [purchased] includes the opening balance, so purchased - paid = balance.
class SupplierRow {
  final Supplier supplier;
  final double purchased;
  final double paid;
  const SupplierRow(this.supplier, this.purchased, this.paid);

  double get balance => purchased - paid;
}

class SupplierTotals {
  final double opening;
  final double purchases;
  final double paid;
  const SupplierTotals({
    required this.opening,
    required this.purchases,
    required this.paid,
  });

  /// What you still owe the supplier.
  double get balance => opening + purchases - paid;
}

/// One line of a supplier's ledger (one purchased item, or one payment).
/// [qty] and [rate] are empty for cash payments and for the opening balance.
class SupplierLine {
  final String date;
  final String description;
  final String billNo;
  final double? qty;
  final double? rate;
  final double purchased;
  final double paid;
  final double balance; // running balance after this line (what you owe)

  const SupplierLine({
    required this.date,
    required this.description,
    this.billNo = '',
    this.qty,
    this.rate,
    this.purchased = 0,
    this.paid = 0,
    required this.balance,
  });
}

class SupplierStatementData {
  final Supplier supplier;
  final String from; // yyyy-MM-dd
  final String to; // yyyy-MM-dd
  final double broughtForward;
  final List<SupplierLine> entries;
  final double totalPurchased;
  final double totalPaid;
  final double paidCash;
  final double paidGoods;
  final double closingBalance;
  final double currentBalance;

  const SupplierStatementData({
    required this.supplier,
    required this.from,
    required this.to,
    required this.broughtForward,
    required this.entries,
    required this.totalPurchased,
    required this.totalPaid,
    required this.paidCash,
    required this.paidGoods,
    required this.closingBalance,
    required this.currentBalance,
  });
}
