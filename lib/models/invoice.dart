/// One item of an invoice, ready to be saved.
/// [productId] is null for an "outside item" (not in stock).
class InvoiceLineInput {
  final int? productId;
  final String name;
  final String packing;
  final double qty;
  final double rate;
  const InvoiceLineInput({
    required this.productId,
    required this.name,
    required this.packing,
    required this.qty,
    required this.rate,
  });

  bool get isOutside => productId == null;
}

/// Thrown when a product does not have enough stock. Nothing is saved.
class InsufficientStockException implements Exception {
  final String productName;
  const InsufficientStockException(this.productName);
}

class SaveResult {
  final String invoiceNo;
  final double total;
  final double previousBalance;
  final double paid;
  final double totalBalance;

  /// Products of this invoice that are now at or below their low-stock limit.
  final List<Map<String, Object?>> lowItems;
  const SaveResult({
    required this.invoiceNo,
    required this.total,
    required this.previousBalance,
    required this.paid,
    required this.totalBalance,
    required this.lowItems,
  });
}
