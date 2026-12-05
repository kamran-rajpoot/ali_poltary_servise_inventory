import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/invoice.dart';
import '../models/product.dart';
import '../models/supplier.dart';
import '../services/product_service.dart';
import '../services/supplier_service.dart';
import 'supplier_statement_page.dart';
import 'suppliers_screen.dart';

class SupplierRecordScreen extends StatefulWidget {
  final int supplierId;
  final VoidCallback onBack;
  const SupplierRecordScreen({
    super.key,
    required this.supplierId,
    required this.onBack,
  });

  @override
  State<SupplierRecordScreen> createState() => _SupplierRecordScreenState();
}

class _SupplierRecordScreenState extends State<SupplierRecordScreen> {
  Supplier? _supplier;
  SupplierTotals? _totals;
  List<SupplierLine> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await SupplierService.get(widget.supplierId);
    final t = await SupplierService.totals(widget.supplierId);
    final e = await SupplierService.ledger(widget.supplierId);
    if (!mounted) return;
    setState(() {
      _supplier = s;
      _totals = t;
      _entries = e;
      _loading = false;
    });
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _edit() async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SupplierFormDialog(supplier: _supplier),
    );
    if (saved == true) {
      _toast('Supplier updated');
      _load();
    }
  }

  Future<void> _pay() async {
    final amount = await showDialog<double>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SupplierPaymentDialog(
        supplierId: widget.supplierId,
        balance: _totals?.balance ?? 0,
      ),
    );
    if (amount != null) {
      _toast('Payment of ${rs(amount)} saved');
      _load();
    }
  }

  Widget _cell(
    String text,
    int flex, {
    bool right = false,
    bool bold = false,
    int maxLines = 1,
  }) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        maxLines: maxLines,
        textAlign: right ? TextAlign.right : TextAlign.left,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }

  /// A small empty gap between columns, so numbers never touch each other.
  Widget get _gap => const SizedBox(width: 10);

  Widget _stat(String label, String value, {Color? color}) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _supplier;
    final t = _totals;
    if (_loading || s == null || t == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final info = [s.phone, s.address].where((x) => x.isNotEmpty).join('  |  ');
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back to suppliers',
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.name,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (info.isNotEmpty)
                      Text(
                        info,
                        style: const TextStyle(color: AppColors.muted),
                      ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: _edit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () =>
                    openSupplierStatement(context, widget.supplierId),
                icon: const Icon(Icons.description_outlined, size: 18),
                label: const Text('Print Statement'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _pay,
                icon: const Icon(Icons.payments_outlined, size: 18),
                label: const Text('Make Payment'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _stat('Total Purchased', rs(t.purchases)),
              const SizedBox(width: 12),
              _stat('Total Paid', rs(t.paid)),
              const SizedBox(width: 12),
              _stat(
                'Balance Payable',
                rs(t.balance),
                color: t.balance > 0 ? AppColors.dangerDark : null,
              ),
            ],
          ),
          if (t.opening != 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'The balance includes an opening balance of ${rs(t.opening)}.',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
          const SizedBox(height: 12),
          Expanded(
            child: Card(
              child: Column(
                children: [
                  Container(
                    color: const Color(0xFFEEF1F8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        _cell('Date', 2, bold: true),
                        _gap,
                        _cell('Description', 5, bold: true),
                        _gap,
                        _cell('Qty', 1, right: true, bold: true),
                        _gap,
                        _cell('Rate', 2, right: true, bold: true),
                        _gap,
                        _cell('Bill No', 2, bold: true),
                        _gap,
                        _cell('Purchased', 2, right: true, bold: true),
                        _gap,
                        _cell('Paid', 2, right: true, bold: true),
                        _gap,
                        _cell('Balance', 2, right: true, bold: true),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _entries.isEmpty
                        ? const Center(child: Text('No transactions yet.'))
                        : ListView.separated(
                            itemCount: _entries.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final e = _entries[i];
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    _cell(
                                      e.date.isEmpty ? '-' : showDate(e.date),
                                      2,
                                    ),
                                    _gap,
                                    _cell(e.description, 5, maxLines: 2),
                                    _gap,
                                    _cell(
                                      e.qty == null ? '-' : qty(e.qty!),
                                      1,
                                      right: true,
                                    ),
                                    _gap,
                                    _cell(
                                      e.rate == null ? '-' : qty(e.rate!),
                                      2,
                                      right: true,
                                    ),
                                    _gap,
                                    _cell(e.billNo.isEmpty ? '-' : e.billNo, 2),
                                    _gap,
                                    _cell(
                                      e.purchased == 0 ? '-' : rs(e.purchased),
                                      2,
                                      right: true,
                                    ),
                                    _gap,
                                    _cell(
                                      e.paid == 0 ? '-' : rs(e.paid),
                                      2,
                                      right: true,
                                    ),
                                    _gap,
                                    _cell(
                                      rs(e.balance),
                                      2,
                                      right: true,
                                      bold: true,
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Payment to a supplier: in cash, or by giving one of your own products.
class SupplierPaymentDialog extends StatefulWidget {
  final int supplierId;
  final double balance;
  const SupplierPaymentDialog({
    super.key,
    required this.supplierId,
    required this.balance,
  });

  @override
  State<SupplierPaymentDialog> createState() => _SupplierPaymentDialogState();
}

class _SupplierPaymentDialogState extends State<SupplierPaymentDialog> {
  String _method = 'cash';
  DateTime _date = DateTime.now();
  final _amount = TextEditingController();
  final _qty = TextEditingController();
  final _rate = TextEditingController();
  final _note = TextEditingController();
  Product? _product;
  Key _productKey = UniqueKey();
  String? _error;
  bool _saving = false;

  static final _decimal = [
    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
  ];

  @override
  void dispose() {
    _amount.dispose();
    _qty.dispose();
    _rate.dispose();
    _note.dispose();
    super.dispose();
  }

  double _num(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '')) ?? 0;

  double get _goodsValue => round2(_num(_qty) * _num(_rate));

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<bool> _confirmMoreThanBalance(double amount) async {
    if (amount <= widget.balance) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Amount is more than the balance'),
        content: Text(
          'You owe ${rs(widget.balance < 0 ? 0 : widget.balance)} but this payment is ${rs(amount)}. '
          'The extra amount will be kept as an advance paid to the supplier. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _error = null);
    final note = _note.text.trim();

    if (_method == 'cash') {
      final amount = round2(_num(_amount));
      if (amount <= 0) {
        setState(() => _error = 'Enter an amount greater than 0.');
        return;
      }
      if (!await _confirmMoreThanBalance(amount)) return;
      setState(() => _saving = true);
      await SupplierService.addCashPayment(
        supplierId: widget.supplierId,
        date: isoDate(_date),
        amount: amount,
        note: note,
      );
      if (mounted) Navigator.pop(context, amount);
      return;
    }

    // Payment in goods
    final p = _product;
    if (p == null) {
      setState(
        () => _error = 'Choose the product you are giving from the list.',
      );
      return;
    }
    final q = _num(_qty);
    final r = _num(_rate);
    if (q <= 0) {
      setState(() => _error = 'Enter a quantity greater than 0.');
      return;
    }
    if (q > p.stockQty) {
      setState(
        () => _error =
            'Not enough stock of "${p.name}" (available: ${qty(p.stockQty)}).',
      );
      return;
    }
    if (r <= 0) {
      setState(() => _error = 'Enter the rate (value) of one unit.');
      return;
    }
    final value = round2(q * r);
    if (!await _confirmMoreThanBalance(value)) return;
    setState(() => _saving = true);
    try {
      await SupplierService.addGoodsPayment(
        supplierId: widget.supplierId,
        date: isoDate(_date),
        productId: p.id!,
        productName: p.name,
        qty: q,
        rate: r,
        note: note,
      );
      if (mounted) Navigator.pop(context, value);
    } on InsufficientStockException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Not enough stock of "${e.productName}". Nothing was saved.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'The payment could not be saved. $e';
        });
      }
    }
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
          _rate.text = p.saleRate == p.saleRate.truncateToDouble()
              ? p.saleRate.toInt().toString()
              : p.saleRate.toString();
        });
      },
      fieldViewBuilder: (context, ctl, focus, onSubmit) => TextField(
        controller: ctl,
        focusNode: focus,
        decoration: const InputDecoration(
          labelText: 'Product you give (type to search)',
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
                    subtitle: Text(
                      '${p.packing}  |  ${rs(p.saleRate)}  |  stock ${qty(p.stockQty)}',
                    ),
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
      title: const Text('Make Payment'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'You owe this supplier: ${rs(widget.balance)}',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'cash',
                    icon: Icon(Icons.payments_outlined),
                    label: Text('Cash'),
                  ),
                  ButtonSegment(
                    value: 'goods',
                    icon: Icon(Icons.inventory_2_outlined),
                    label: Text('Goods (product)'),
                  ),
                ],
                selected: {_method},
                onSelectionChanged: (s) => setState(() {
                  _method = s.first;
                  _error = null;
                }),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today, size: 16),
                label: Text('Date: ${showDate(isoDate(_date))}'),
              ),
              const SizedBox(height: 12),
              if (_method == 'cash')
                TextField(
                  controller: _amount,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: _decimal,
                  decoration: const InputDecoration(
                    labelText: 'Amount paid (Rs)',
                  ),
                )
              else ...[
                _productField(),
                if (_product != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'In stock: ${qty(_product!.stockQty)}  |  packing: ${_product!.packing.isEmpty ? '-' : _product!.packing}',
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
                        decoration: const InputDecoration(
                          labelText: 'Rate (Rs)',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(labelText: 'Value'),
                        child: Text(
                          rs(_goodsValue),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'The product is taken out of your stock, and its value is taken off what you owe.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _note,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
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
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Please wait...' : 'Save Payment'),
        ),
      ],
    );
  }
}
