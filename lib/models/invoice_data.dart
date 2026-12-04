class InvoiceItemData {
  final String name;
  final String packing;
  final double qty;
  final double rate;
  final double amount;
  const InvoiceItemData({
    required this.name,
    required this.packing,
    required this.qty,
    required this.rate,
    required this.amount,
  });
}

/// Everything needed to print one invoice, loaded from the saved records.
class InvoiceData {
  final String invoiceNo;
  final String date;
  final String customerName;
  final String customerAddress;
  final String customerPhone;
  final String salesman;
  final String remarks;
  final List<InvoiceItemData> items;
  final double total;
  final double previousBalance;
  final double paid;
  final double totalBalance;
  const InvoiceData({
    required this.invoiceNo,
    required this.date,
    required this.customerName,
    required this.customerAddress,
    required this.customerPhone,
    required this.salesman,
    required this.remarks,
    required this.items,
    required this.total,
    required this.previousBalance,
    required this.paid,
    required this.totalBalance,
  });
}
