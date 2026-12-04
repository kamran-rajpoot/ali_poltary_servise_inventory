const productCategories = ['Feed', 'Medicine', 'Chicks', 'Equipment', 'Other'];

class Product {
  final int? id;
  final String name;
  final String category;
  final String packing;
  final double purchaseRate;
  final double saleRate;
  final double stockQty;
  final double lowStockLimit;
  final String? expiryDate;

  const Product({
    this.id,
    required this.name,
    this.category = 'Other',
    this.packing = '',
    this.purchaseRate = 0,
    required this.saleRate,
    required this.stockQty,
    required this.lowStockLimit,
    this.expiryDate,
  });

  bool get isLow => stockQty <= lowStockLimit;
  bool get isOut => stockQty <= 0;

  /// 'Out of Stock', 'Low' or 'OK'
  String get status => isOut ? 'Out of Stock' : (isLow ? 'Low' : 'OK');

  factory Product.fromMap(Map<String, Object?> m) => Product(
    id: m['id'] as int?,
    name: m['name'] as String,
    category: (m['category'] as String?) ?? 'Other',
    packing: (m['packing'] as String?) ?? '',
    purchaseRate: (m['purchase_rate'] as num).toDouble(),
    saleRate: (m['sale_rate'] as num).toDouble(),
    stockQty: (m['stock_qty'] as num).toDouble(),
    lowStockLimit: (m['low_stock_limit'] as num).toDouble(),
    expiryDate: m['expiry_date'] as String?,
  );

  Map<String, Object?> toMap() => {
    'name': name,
    'category': category,
    'packing': packing,
    'purchase_rate': purchaseRate,
    'sale_rate': saleRate,
    'stock_qty': stockQty,
    'low_stock_limit': lowStockLimit,
    'expiry_date': expiryDate,
  };
}
