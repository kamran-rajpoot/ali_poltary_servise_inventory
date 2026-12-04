import '../db/database.dart';
import '../models/product.dart';
import 'app_state.dart';

class ProductService {
  /// Search by name, category or packing. Shows at most [limit] rows.
  static Future<List<Product>> search(String q, {int limit = 50}) async {
    final db = await AppDatabase.instance;
    final like = '%${q.trim()}%';
    final rows = await db.query(
      'products',
      where: 'name LIKE ? OR category LIKE ? OR packing LIKE ?',
      whereArgs: [like, like, like],
      orderBy: 'name COLLATE NOCASE',
      limit: limit,
    );
    return rows.map(Product.fromMap).toList();
  }

  static Future<int> count() async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery('SELECT COUNT(*) AS c FROM products');
    return (r.first['c'] as num).toInt();
  }

  /// True if another product has the same name and packing.
  static Future<bool> exists(
    String name,
    String packing, {
    int? excludeId,
  }) async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM products '
      'WHERE LOWER(name) = LOWER(?) AND LOWER(COALESCE(packing, \'\')) = LOWER(?) '
      'AND id != ?',
      [name.trim(), packing.trim(), excludeId ?? -1],
    );
    return (r.first['c'] as num) > 0;
  }

  static Future<void> add(Product p) async {
    final db = await AppDatabase.instance;
    await db.insert('products', p.toMap());
    await refreshLowStock();
  }

  static Future<void> update(Product p) async {
    final db = await AppDatabase.instance;
    await db.update('products', p.toMap(), where: 'id = ?', whereArgs: [p.id]);
    await refreshLowStock();
  }

  /// A product with sales or purchases must not be deleted.
  static Future<bool> isUsed(int id) async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery(
      'SELECT (SELECT COUNT(*) FROM sales WHERE product_id = ?) + '
      '(SELECT COUNT(*) FROM purchases WHERE product_id = ?) AS c',
      [id, id],
    );
    return (r.first['c'] as num) > 0;
  }

  static Future<void> delete(int id) async {
    final db = await AppDatabase.instance;
    await db.delete('products', where: 'id = ?', whereArgs: [id]);
    await refreshLowStock();
  }
}
