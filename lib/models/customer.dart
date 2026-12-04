class Customer {
  final int? id;
  final String name;
  final String ref;
  final String phone;
  final String address;
  final String notes;
  final double openingBalance;
  final String? createdAt;

  const Customer({
    this.id,
    required this.name,
    this.ref = '',
    this.phone = '',
    this.address = '',
    this.notes = '',
    this.openingBalance = 0,
    this.createdAt,
  });

  factory Customer.fromMap(Map<String, Object?> m) => Customer(
    id: m['id'] as int?,
    name: m['name'] as String,
    ref: (m['ref'] as String?) ?? '',
    phone: (m['phone'] as String?) ?? '',
    address: (m['address'] as String?) ?? '',
    notes: (m['notes'] as String?) ?? '',
    openingBalance: (m['opening_balance'] as num).toDouble(),
    createdAt: m['created_at'] as String?,
  );

  Map<String, Object?> toMap() => {
    'name': name,
    'ref': ref,
    'phone': phone,
    'address': address,
    'notes': notes,
    'opening_balance': openingBalance,
    'created_at': createdAt,
  };
}

/// A customer with ledger totals, used by the Customers list.
class CustomerRow {
  final Customer customer;
  final double debit;
  final double credit;
  const CustomerRow(this.customer, this.debit, this.credit);

  double get balance => debit - credit;
}

/// One line of the customer's ledger (Customer Record screen).
class LedgerEntry {
  final String date;
  final String description;
  final String invoiceNo;
  final double purchased;
  final double paid;
  final double balance; // running balance after this line
  const LedgerEntry({
    required this.date,
    required this.description,
    this.invoiceNo = '',
    this.purchased = 0,
    this.paid = 0,
    required this.balance,
  });
}
