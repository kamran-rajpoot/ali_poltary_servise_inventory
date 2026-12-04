import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/product.dart';
import '../services/product_service.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<Product> _items = [];
  int _total = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _load);
  }

  Future<void> _load() async {
    final items = await ProductService.search(_search.text);
    final total = await ProductService.count();
    if (!mounted) return;
    setState(() {
      _items = items;
      _total = total;
      _loading = false;
    });
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openForm([Product? p]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProductFormDialog(product: p),
    );
    if (saved == true) {
      _toast(p == null ? 'Product added' : 'Product updated');
      _load();
    }
  }

  Future<void> _delete(Product p) async {
    if (await ProductService.isUsed(p.id!)) {
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Cannot delete'),
          content: Text(
            '"${p.name}" already has sale or purchase records, so it cannot be deleted.\n'
            'Set its stock to 0 instead.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete product'),
        content: Text('Delete "${p.name}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ProductService.delete(p.id!);
      _toast('Product deleted');
      _load();
    }
  }

  Widget _statusText(Product p) {
    if (p.isOut) {
      return const Text(
        'Out of Stock',
        style: TextStyle(
          color: AppColors.dangerDark,
          fontWeight: FontWeight.bold,
        ),
      );
    }
    if (p.isLow) {
      return const Text(
        'Low',
        style: TextStyle(
          color: AppColors.dangerDark,
          fontWeight: FontWeight.bold,
        ),
      );
    }
    return const Text('OK');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Products',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                    hintText: 'Search by name, category or packing',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: _onSearchChanged,
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: () => _openForm(),
                icon: const Icon(Icons.add),
                label: const Text('Add New Product'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Card(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _items.isEmpty
                  ? Center(
                      child: Text(
                        _total == 0
                            ? 'No products yet. Click "Add New Product".'
                            : 'No products match your search.',
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, c) => SingleChildScrollView(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minWidth: c.maxWidth),
                            child: DataTable(
                              columns: const [
                                DataColumn(label: Text('Product Name')),
                                DataColumn(label: Text('Category')),
                                DataColumn(label: Text('Packing')),
                                DataColumn(
                                  label: Text('Sale Rate'),
                                  numeric: true,
                                ),
                                DataColumn(label: Text('Stock'), numeric: true),
                                DataColumn(label: Text('Status')),
                                DataColumn(label: Text('Actions')),
                              ],
                              rows: [
                                for (final p in _items)
                                  DataRow(
                                    cells: [
                                      DataCell(Text(p.name)),
                                      DataCell(Text(p.category)),
                                      DataCell(Text(p.packing)),
                                      DataCell(Text(rs(p.saleRate))),
                                      DataCell(Text(qty(p.stockQty))),
                                      DataCell(_statusText(p)),
                                      DataCell(
                                        Row(
                                          children: [
                                            OutlinedButton(
                                              onPressed: () => _openForm(p),
                                              child: const Text('Edit'),
                                            ),
                                            const SizedBox(width: 8),
                                            OutlinedButton(
                                              onPressed: () => _delete(p),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: const Color(
                                                  0xFFA52222,
                                                ),
                                                side: const BorderSide(
                                                  color: AppColors.danger,
                                                ),
                                              ),
                                              child: const Text('Delete'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _total > _items.length
                  ? 'Showing ${_items.length} of $_total products. Use search to find others.'
                  : '$_total product(s)',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class ProductFormDialog extends StatefulWidget {
  final Product? product;
  const ProductFormDialog({super.key, this.product});

  @override
  State<ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _packing;
  late final TextEditingController _rate;
  late final TextEditingController _stock;
  late final TextEditingController _limit;
  late final List<String> _categories;
  late String _category;
  String? _error;
  bool _saving = false;

  static String _s(double v) =>
      v == v.truncateToDouble() ? v.toInt().toString() : v.toString();

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _name = TextEditingController(text: p?.name ?? '');
    _packing = TextEditingController(text: p?.packing ?? '');
    _rate = TextEditingController(text: p == null ? '' : _s(p.saleRate));
    _stock = TextEditingController(text: p == null ? '0' : _s(p.stockQty));
    _limit = TextEditingController(
      text: p == null ? '10' : _s(p.lowStockLimit),
    );
    _categories = [...productCategories];
    final c = p?.category ?? '';
    if (c.isNotEmpty && !_categories.contains(c)) _categories.add(c);
    _category = c.isEmpty ? _categories.first : c;
  }

  @override
  void dispose() {
    _name.dispose();
    _packing.dispose();
    _rate.dispose();
    _stock.dispose();
    _limit.dispose();
    super.dispose();
  }

  double _val(TextEditingController c) =>
      double.parse(c.text.trim().replaceAll(',', ''));

  String? _numValidator(String? v) {
    final n = double.tryParse((v ?? '').trim().replaceAll(',', ''));
    return (n == null || n < 0) ? 'Enter a number' : null;
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final old = widget.product;
    final name = _name.text.trim();
    final packing = _packing.text.trim();

    if (await ProductService.exists(name, packing, excludeId: old?.id)) {
      setState(() {
        _saving = false;
        _error = 'A product with this name and packing already exists.';
      });
      return;
    }

    final p = Product(
      id: old?.id,
      name: name,
      category: _category,
      packing: packing,
      purchaseRate: old?.purchaseRate ?? 0,
      saleRate: round2(_val(_rate)),
      stockQty: round2(_val(_stock)),
      lowStockLimit: round2(_val(_limit)),
      expiryDate: old?.expiryDate,
    );
    if (old == null) {
      await ProductService.add(p);
    } else {
      await ProductService.update(p);
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final numFormat = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
    return AlertDialog(
      title: Text(widget.product == null ? 'Add New Product' : 'Edit Product'),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Product Name'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter a product name'
                    : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: [
                        for (final c in _categories)
                          DropdownMenuItem(value: c, child: Text(c)),
                      ],
                      onChanged: (v) => setState(() => _category = v!),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _packing,
                      decoration: const InputDecoration(
                        labelText: 'Packing',
                        hintText: 'e.g. Bag',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _rate,
                      keyboardType: TextInputType.number,
                      inputFormatters: numFormat,
                      decoration: const InputDecoration(
                        labelText: 'Sale Rate (Rs)',
                      ),
                      validator: _numValidator,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _stock,
                      keyboardType: TextInputType.number,
                      inputFormatters: numFormat,
                      decoration: const InputDecoration(labelText: 'Stock'),
                      validator: _numValidator,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _limit,
                      keyboardType: TextInputType.number,
                      inputFormatters: numFormat,
                      decoration: const InputDecoration(
                        labelText: 'Low Stock Limit',
                      ),
                      validator: _numValidator,
                    ),
                  ),
                ],
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.dangerDark),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
