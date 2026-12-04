import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/product.dart';
import '../models/purchase.dart';
import '../services/product_service.dart';
import '../services/purchase_service.dart';

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  static String get _thisMonth => DateFormat('yyyy-MM').format(DateTime.now());

  final _search = TextEditingController();
  Timer? _debounce;
  String? _month = _thisMonth;
  // Starts with the current month so the dropdown value always exists in its items
  List<String> _months = [_thisMonth];
  List<PurchaseRow> _rows = [];
  PurchaseStats _stats = const PurchaseStats(0, 0, 0);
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

  static String _monthLabel(String m) =>
      DateFormat('MMMM yyyy').format(DateTime.parse('$m-01'));

  Future<void> _load() async {
    final months = <String>{...await PurchaseService.months()};
    months.add(_thisMonth);
    if (_month != null) months.add(_month!);
    final sorted = months.toList()..sort((a, b) => b.compareTo(a));
    final rows = await PurchaseService.list(month: _month, q: _search.text);
    final stats = await PurchaseService.stats(month: _month, q: _search.text);
    if (!mounted) return;
    setState(() {
      _months = sorted;
      _rows = rows;
      _stats = stats;
      _loading = false;
    });
  }

  Future<void> _add() async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PurchaseFormDialog(onSaved: _load),
    );
    _load();
  }

  Widget _stat(String label, String value) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- table layout: fixed widths for numbers, flexible for names ----

  static const double _gap = 12;
  static const double _tableMinWidth = 980;

  /// One table line (header or data row). Order of [v]:
  /// date, bought from, product, packing, qty, rate, amount, bill no.
  Widget _line(List<String> v, {bool bold = false}) {
    Widget t(String s, {bool right = false, bool strong = false}) => Text(
      s,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: right ? TextAlign.right : TextAlign.left,
      style: TextStyle(
        fontWeight: (bold || strong) ? FontWeight.bold : FontWeight.normal,
      ),
    );
    return Row(
      children: [
        SizedBox(width: 104, child: t(v[0])),
        const SizedBox(width: _gap),
        Expanded(flex: 3, child: t(v[1])),
        const SizedBox(width: _gap),
        Expanded(flex: 4, child: t(v[2])),
        const SizedBox(width: _gap),
        SizedBox(width: 100, child: t(v[3])),
        const SizedBox(width: _gap),
        SizedBox(width: 72, child: t(v[4], right: true)),
        const SizedBox(width: _gap),
        SizedBox(width: 112, child: t(v[5], right: true)),
        const SizedBox(width: _gap),
        SizedBox(width: 132, child: t(v[6], right: true, strong: true)),
        const SizedBox(
          width: _gap * 2,
        ), // extra space between Amount and Bill No
        SizedBox(width: 120, child: t(v[7])),
      ],
    );
  }

  Widget _table() {
    return Card(
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth < _tableMinWidth ? _tableMinWidth : c.maxWidth;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: w,
              child: Column(
                children: [
                  Container(
                    color: const Color(0xFFEEF1F8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: _line(const [
                      'Date',
                      'Bought From',
                      'Product',
                      'Packing',
                      'Qty',
                      'Rate',
                      'Amount',
                      'Bill No',
                    ], bold: true),
                  ),
                  Expanded(
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : _rows.isEmpty
                        ? const Center(
                            child: Text(
                              'No purchases found. Click "Add Purchase".',
                            ),
                          )
                        : ListView.separated(
                            itemCount: _rows.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final r = _rows[i];
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                child: _line([
                                  showDate(r.date),
                                  r.supplier,
                                  r.productName,
                                  r.packing,
                                  qty(r.qty),
                                  rs(r.rate),
                                  rs(r.amount),
                                  r.billNo.isEmpty ? '-' : r.billNo,
                                ]),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final periodLabel = _month == null ? 'All months' : _monthLabel(_month!);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Purchases',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _stat('Total Purchased ($periodLabel)', rs(_stats.total)),
              const SizedBox(width: 12),
              _stat('Purchase Entries', '${_stats.entries}'),
              const SizedBox(width: 12),
              _stat('Suppliers', '${_stats.suppliers}'),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                    hintText: 'Search by product, supplier or bill no',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: _onSearchChanged,
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.black38),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: DropdownButton<String>(
                  value: _month ?? 'all',
                  underline: const SizedBox.shrink(),
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('All months'),
                    ),
                    for (final m in _months)
                      DropdownMenuItem(value: m, child: Text(_monthLabel(m))),
                  ],
                  onChanged: (v) {
                    setState(() => _month = v == 'all' ? null : v);
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.add),
                label: const Text('Add Purchase'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(child: _table()),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _stats.entries > _rows.length
                  ? 'Showing the latest ${_rows.length} of ${_stats.entries} entries. Use search or the month filter.'
                  : 'Saving a purchase adds its quantity to the product stock.',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Add Purchase popup (one product per entry).
class PurchaseFormDialog extends StatefulWidget {
  final VoidCallback onSaved;
  const PurchaseFormDialog({super.key, required this.onSaved});

  @override
  State<PurchaseFormDialog> createState() => _PurchaseFormDialogState();
}

class _PurchaseFormDialogState extends State<PurchaseFormDialog> {
  DateTime _date = DateTime.now();
  final _bill = TextEditingController();
  final _qty = TextEditingController();
  final _rate = TextEditingController();
  String _supplier = '';
  Product? _product;
  Key _productKey = UniqueKey();
  String? _error;
  String? _info;
  bool _saving = false;

  static final _decimal = [
    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
  ];

  @override
  void dispose() {
    _bill.dispose();
    _qty.dispose();
    _rate.dispose();
    super.dispose();
  }

  double get _qtyVal =>
      double.tryParse(_qty.text.trim().replaceAll(',', '')) ?? 0;
  double get _rateVal =>
      double.tryParse(_rate.text.trim().replaceAll(',', '')) ?? 0;
  double get _amount => round2(_qtyVal * _rateVal);

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save({required bool addAnother}) async {
    if (_saving) return;
    String? err;
    if (_supplier.trim().isEmpty) {
      err = 'Enter the supplier name (where you bought from).';
    } else if (_product == null) {
      err = 'Choose the product from the suggestion list.';
    } else if (_qtyVal <= 0) {
      err = 'Enter a quantity greater than 0.';
    } else if (_rateVal <= 0) {
      err = 'Enter a rate greater than 0.';
    }
    if (err != null) {
      setState(() {
        _error = err;
        _info = null;
      });
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final name = _product!.name;
    try {
      await PurchaseService.add(
        date: isoDate(_date),
        supplier: _supplier.trim(),
        productId: _product!.id!,
        qty: _qtyVal,
        rate: _rateVal,
        billNo: _bill.text.trim(),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'The purchase could not be saved. $e';
        });
      }
      return;
    }
    widget.onSaved();
    if (!mounted) return;
    if (addAnother) {
      setState(() {
        _saving = false;
        _product = null;
        _productKey = UniqueKey();
        _qty.clear();
        _rate.clear();
        _info = 'Saved: $name. Add the next item.';
      });
    } else {
      Navigator.pop(context);
    }
  }

  Widget _supplierField() {
    return Autocomplete<String>(
      optionsBuilder: (v) async {
        final q = v.text.trim();
        if (q.isEmpty) return const Iterable<String>.empty();
        return PurchaseService.suppliers(q);
      },
      onSelected: (s) => _supplier = s,
      fieldViewBuilder: (context, ctl, focus, onSubmit) => TextField(
        controller: ctl,
        focusNode: focus,
        decoration: const InputDecoration(
          labelText: 'Bought From (supplier)',
          hintText: 'e.g. Al-Madina Feed Mills',
        ),
        onChanged: (t) => _supplier = t,
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220, maxWidth: 480),
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (final s in options)
                  ListTile(
                    dense: true,
                    title: Text(s),
                    onTap: () => onSelected(s),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _productField() {
    return Autocomplete<Product>(
      key: _productKey,
      displayStringForOption: (p) => p.name,
      optionsBuilder: (v) async {
        final q = v.text.trim();
        if (q.isEmpty) return const Iterable<Product>.empty();
        return ProductService.search(q, limit: 15);
      },
      onSelected: (p) {
        setState(() {
          _product = p;
          if (p.purchaseRate > 0) {
            _rate.text = p.purchaseRate == p.purchaseRate.truncateToDouble()
                ? p.purchaseRate.toInt().toString()
                : p.purchaseRate.toString();
          }
        });
      },
      fieldViewBuilder: (context, ctl, focus, onSubmit) => TextField(
        controller: ctl,
        focusNode: focus,
        decoration: const InputDecoration(
          labelText: 'Product (type to search)',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (t) {
          if (_product != null && t != _product!.name) {
            setState(() => _product = null);
          }
        },
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240, maxWidth: 480),
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (final p in options)
                  ListTile(
                    dense: true,
                    title: Text(p.name),
                    subtitle: Text('${p.packing}  |  stock ${qty(p.stockQty)}'),
                    onTap: () => onSelected(p),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Purchase'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(showDate(isoDate(_date))),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _bill,
                      decoration: const InputDecoration(
                        labelText: 'Bill No (optional)',
                        hintText: 'e.g. B-1182',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _supplierField(),
              const SizedBox(height: 12),
              _productField(),
              if (_product != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Packing: ${_product!.packing.isEmpty ? '-' : _product!.packing}   |   '
                    'Current stock: ${qty(_product!.stockQty)}',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _qty,
                      keyboardType: TextInputType.number,
                      inputFormatters: _decimal,
                      decoration: const InputDecoration(labelText: 'Qty'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _rate,
                      keyboardType: TextInputType.number,
                      inputFormatters: _decimal,
                      decoration: const InputDecoration(labelText: 'Rate (Rs)'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Amount'),
                      child: Text(
                        rs(_amount),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Saving adds this quantity to the product stock.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              if (_info != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _info!,
                    style: const TextStyle(color: Color(0xFF2B8A3E)),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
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
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        OutlinedButton(
          onPressed: _saving ? null : () => _save(addAnother: true),
          child: const Text('Save & Add Another'),
        ),
        FilledButton(
          onPressed: _saving ? null : () => _save(addAnother: false),
          child: const Text('Save Purchase'),
        ),
      ],
    );
  }
}
