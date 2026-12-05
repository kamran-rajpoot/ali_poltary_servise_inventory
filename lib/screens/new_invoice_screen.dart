import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../db/database.dart';
import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/product.dart';
import '../services/customer_service.dart';
import '../services/invoice_service.dart';
import '../services/product_service.dart';
import '../widgets/low_stock_dialog.dart';
import 'invoice_preview_page.dart';

/// One invoice row. A normal row uses a stock product.
/// An "outside" row is typed by hand: it is not in stock.
class _Line {
  final Key key = UniqueKey();
  final bool outside;
  Product? product;
  String typed = '';
  final TextEditingController nameCtl = TextEditingController();
  final TextEditingController packingCtl = TextEditingController();
  final TextEditingController qtyCtl = TextEditingController();
  final TextEditingController rateCtl = TextEditingController();

  _Line({this.outside = false});

  double get qtyVal =>
      double.tryParse(qtyCtl.text.trim().replaceAll(',', '')) ?? 0;
  double get rateVal =>
      double.tryParse(rateCtl.text.trim().replaceAll(',', '')) ?? 0;
  double get amount => round2(qtyVal * rateVal);

  String get outsideName => nameCtl.text.trim().replaceAll(RegExp(r'\s+'), ' ');

  bool get isEmpty => outside
      ? (nameCtl.text.trim().isEmpty &&
            qtyCtl.text.trim().isEmpty &&
            rateCtl.text.trim().isEmpty)
      : (product == null && typed.trim().isEmpty && qtyCtl.text.trim().isEmpty);

  void dispose() {
    nameCtl.dispose();
    packingCtl.dispose();
    qtyCtl.dispose();
    rateCtl.dispose();
  }
}

class NewInvoiceScreen extends StatefulWidget {
  const NewInvoiceScreen({super.key});

  @override
  State<NewInvoiceScreen> createState() => _NewInvoiceScreenState();
}

class _NewInvoiceScreenState extends State<NewInvoiceScreen> {
  CustomerRow? _cust;
  double _prev = 0;
  Key _custKey = UniqueKey();
  DateTime _date = DateTime.now();
  final _salesman = TextEditingController();
  final _remarks = TextEditingController();
  final _paid = TextEditingController();
  List<_Line> _lines = List.generate(5, (_) => _Line());
  String _nextNo = '';
  bool _saving = false;

  static final _decimal = [
    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
  ];

  @override
  void initState() {
    super.initState();
    _loadNo();
  }

  @override
  void dispose() {
    _salesman.dispose();
    _remarks.dispose();
    _paid.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  Future<void> _loadNo() async {
    final db = await AppDatabase.instance;
    final no = await AppDatabase.nextInvoiceNo(db);
    if (mounted) setState(() => _nextNo = no);
  }

  double get _total => round2(_lines.fold(0.0, (s, l) => s + l.amount));
  double get _paidVal =>
      double.tryParse(_paid.text.trim().replaceAll(',', '')) ?? 0;
  double get _balance => round2(_prev + _total - _paidVal);

  Future<void> _alert(String title, String message) {
    return showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _date = d);
  }

  /// Returns an error message, or null when the invoice can be saved.
  String? _validate(List<_Line> used) {
    if (_cust == null) return 'Select a customer from the list.';
    if (used.isEmpty) return 'Add at least one product.';
    final seen = <int>{};
    for (var i = 0; i < _lines.length; i++) {
      final l = _lines[i];
      if (l.isEmpty) continue;
      final row = i + 1;

      if (l.outside) {
        if (l.outsideName.isEmpty) {
          return 'Row $row: enter the name of the outside item.';
        }
        if (l.qtyVal <= 0) return 'Row $row: enter a quantity greater than 0.';
        if (l.rateVal <= 0) return 'Row $row: enter a rate greater than 0.';
        continue;
      }

      if (l.product == null) {
        return 'Row $row: choose the product from the suggestion list, '
            'or use "Add Outside Item" for something that is not in stock.';
      }
      if (l.qtyVal <= 0) return 'Row $row: enter a quantity greater than 0.';
      if (l.rateVal <= 0) return 'Row $row: enter a rate greater than 0.';
      if (l.qtyVal > l.product!.stockQty) {
        return 'Row $row: not enough stock for "${l.product!.name}" '
            '(available: ${qty(l.product!.stockQty)}).';
      }
      if (!seen.add(l.product!.id!)) {
        return 'Row $row: "${l.product!.name}" is already in another row. '
            'Combine them into one row.';
      }
    }
    if (_paidVal < 0) return 'Paid Now cannot be negative.';
    if (_paidVal > _total)
      return 'Paid Now cannot be more than the Invoice Total.';
    return null;
  }

  Future<void> _generate() async {
    if (_saving) return;
    final used = _lines.where((l) => !l.isEmpty).toList();
    final error = _validate(used);
    if (error != null) {
      await _alert('Cannot save invoice', error);
      return;
    }
    setState(() => _saving = true);
    try {
      final result = await InvoiceService.save(
        customerId: _cust!.customer.id!,
        date: isoDate(_date),
        salesman: _salesman.text.trim(),
        remarks: _remarks.text.trim(),
        paid: _paidVal,
        lines: [
          for (final l in used)
            if (l.outside)
              InvoiceLineInput(
                productId: null,
                name: l.outsideName,
                packing: l.packingCtl.text.trim(),
                qty: l.qtyVal,
                rate: l.rateVal,
              )
            else
              InvoiceLineInput(
                productId: l.product!.id!,
                name: l.product!.name,
                packing: l.product!.packing,
                qty: l.qtyVal,
                rate: l.rateVal,
              ),
        ],
      );
      if (!mounted) return;
      final wantPrint = await _showSaved(result);
      if (wantPrint == true && mounted) {
        await openInvoicePreview(context, result.invoiceNo);
      }
      if (!mounted) return;
      if (result.lowItems.isNotEmpty) {
        await showLowStockDialog(
          context,
          result.lowItems,
          title: 'Low stock warning',
        );
      }
      _reset();
    } on InsufficientStockException catch (e) {
      if (mounted) {
        await _alert(
          'Not enough stock',
          'Not enough stock for "${e.productName}". Nothing was saved.',
        );
      }
    } catch (e) {
      if (mounted) {
        await _alert('Error', 'The invoice could not be saved.\n$e');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool?> _showSaved(SaveResult r) {
    Widget row(String a, String b, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(a)),
          Text(
            b,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: Text('Invoice ${r.invoiceNo} saved'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row('Invoice Total', rs(r.total)),
              row('Previous Balance', rs(r.previousBalance)),
              row('Paid Now', rs(r.paid)),
              const Divider(),
              row('Total Balance', rs(r.totalBalance), bold: true),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(c, true),
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print / PDF'),
          ),
        ],
      ),
    );
  }

  void _reset() {
    for (final l in _lines) {
      l.dispose();
    }
    setState(() {
      _lines = List.generate(5, (_) => _Line());
      _cust = null;
      _prev = 0;
      _custKey = UniqueKey();
      _date = DateTime.now();
      _paid.clear();
      _remarks.clear();
    });
    _loadNo();
  }

  void _removeLine(int i) {
    if (_lines.length == 1) return;
    setState(() {
      _lines[i].dispose();
      _lines.removeAt(i);
    });
  }

  // ---------- widgets ----------

  Widget _customerField() {
    return Autocomplete<CustomerRow>(
      key: _custKey,
      displayStringForOption: (r) => r.customer.name,
      optionsBuilder: (v) async {
        final q = v.text.trim();
        if (q.isEmpty) return const Iterable<CustomerRow>.empty();
        return CustomerService.search(q, limit: 15);
      },
      onSelected: (r) async {
        final t = await AppDatabase.customerTotals(r.customer.id!);
        if (!mounted) return;
        setState(() {
          _cust = r;
          _prev = round2(t['balance']!);
        });
      },
      fieldViewBuilder: (context, ctl, focus, onSubmit) => TextField(
        controller: ctl,
        focusNode: focus,
        decoration: const InputDecoration(
          labelText: 'Customer (type to search)',
          prefixIcon: Icon(Icons.person_search),
        ),
        onChanged: (t) {
          if (_cust != null && t != _cust!.customer.name) {
            setState(() {
              _cust = null;
              _prev = 0;
            });
          }
        },
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260, maxWidth: 420),
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (final r in options)
                  ListTile(
                    dense: true,
                    title: Text(r.customer.name),
                    subtitle: Text(
                      '${r.customer.ref}  |  balance ${rs(r.balance)}',
                    ),
                    onTap: () => onSelected(r),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _productField(_Line line) {
    return Autocomplete<Product>(
      key: line.key,
      displayStringForOption: (p) => p.name,
      optionsBuilder: (v) async {
        final q = v.text.trim();
        if (q.isEmpty) return const Iterable<Product>.empty();
        return ProductService.search(q, limit: 15);
      },
      onSelected: (p) {
        setState(() {
          line.product = p;
          line.typed = p.name;
          line.rateCtl.text = p.saleRate == p.saleRate.truncateToDouble()
              ? p.saleRate.toInt().toString()
              : p.saleRate.toString();
        });
      },
      fieldViewBuilder: (context, ctl, focus, onSubmit) => TextField(
        controller: ctl,
        focusNode: focus,
        decoration: const InputDecoration(hintText: 'Type product name'),
        onChanged: (t) {
          line.typed = t;
          if (line.product != null && t != line.product!.name) {
            setState(() {
              line.product = null;
              line.rateCtl.clear();
            });
          }
        },
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260, maxWidth: 460),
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

  Widget _lineRow(int i) {
    final l = _lines[i];
    if (l.outside) return _outsideRow(i);
    final over = l.product != null && l.qtyVal > l.product!.stockQty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 36, child: Text('${i + 1}')),
          Expanded(flex: 5, child: _productField(l)),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: Text(l.product?.packing ?? '')),
          Expanded(
            flex: 2,
            child: TextField(
              controller: l.qtyCtl,
              keyboardType: TextInputType.number,
              inputFormatters: _decimal,
              decoration: InputDecoration(
                hintText: 'Qty',
                errorText: over ? 'Max ${qty(l.product!.stockQty)}' : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(
              controller: l.rateCtl,
              keyboardType: TextInputType.number,
              inputFormatters: _decimal,
              decoration: const InputDecoration(hintText: 'Rate'),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              l.amount == 0 ? '' : rs(l.amount),
              textAlign: TextAlign.right,
            ),
          ),
          IconButton(
            tooltip: 'Remove row',
            onPressed: _lines.length == 1 ? null : () => _removeLine(i),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }

  /// Row for an item that is not in stock: everything is typed by hand.
  Widget _outsideRow(int i) {
    final l = _lines[i];
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Text('${i + 1}', textAlign: TextAlign.center),
          ),
          Expanded(
            flex: 5,
            child: TextField(
              controller: l.nameCtl,
              decoration: const InputDecoration(
                hintText: 'Outside item name',
                prefixIcon: Icon(Icons.local_shipping_outlined, size: 18),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(
              controller: l.packingCtl,
              decoration: const InputDecoration(hintText: 'Packing'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(
              controller: l.qtyCtl,
              keyboardType: TextInputType.number,
              inputFormatters: _decimal,
              decoration: const InputDecoration(hintText: 'Qty'),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(
              controller: l.rateCtl,
              keyboardType: TextInputType.number,
              inputFormatters: _decimal,
              decoration: const InputDecoration(hintText: 'Rate'),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              l.amount == 0 ? '' : rs(l.amount),
              textAlign: TextAlign.right,
            ),
          ),
          IconButton(
            tooltip: 'Remove row',
            onPressed: _lines.length == 1 ? null : () => _removeLine(i),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _headCell(String t, int flex, {bool right = false}) => Expanded(
    flex: flex,
    child: Text(
      t,
      textAlign: right ? TextAlign.right : TextAlign.left,
      style: const TextStyle(fontWeight: FontWeight.bold),
    ),
  );

  Widget _totalRow(String a, String b, {bool bold = false, Color? color}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(a, style: const TextStyle(color: AppColors.muted)),
            ),
            Text(
              b,
              style: TextStyle(
                fontSize: bold ? 20 : 15,
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'New Sale Invoice',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(flex: 4, child: _customerField()),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 120,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Invoice #',
                          ),
                          child: Text(_nextNo),
                        ),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(showDate(isoDate(_date))),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _salesman,
                          decoration: const InputDecoration(
                            labelText: 'Sales Man',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _remarks,
                    decoration: const InputDecoration(
                      labelText: 'Remarks (optional)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const SizedBox(width: 36),
                              _headCell('Product Name', 5),
                              const SizedBox(width: 8),
                              _headCell('Packing', 2),
                              const SizedBox(width: 8),
                              _headCell('Qty', 2),
                              const SizedBox(width: 8),
                              _headCell('Rate', 2),
                              _headCell('Amount', 2, right: true),
                              const SizedBox(width: 40),
                            ],
                          ),
                          const Divider(),
                          Expanded(
                            child: ListView(
                              children: [
                                for (var i = 0; i < _lines.length; i++)
                                  _lineRow(i),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () =>
                                          setState(() => _lines.add(_Line())),
                                      icon: const Icon(Icons.add),
                                      label: const Text('Add Row'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => setState(
                                        () => _lines.add(_Line(outside: true)),
                                      ),
                                      icon: const Icon(
                                        Icons.local_shipping_outlined,
                                      ),
                                      label: const Text('Add Outside Item'),
                                    ),
                                  ],
                                ),
                                const Padding(
                                  padding: EdgeInsets.fromLTRB(4, 4, 4, 0),
                                  child: Text(
                                    'Outside item = something you get from outside for the customer. It is not in stock, so stock is not checked or reduced, '
                                    'but it is saved on the invoice and in the customer\'s account.',
                                    style: TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 300,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _totalRow('Invoice Total', rs(_total), bold: true),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _paid,
                            keyboardType: TextInputType.number,
                            inputFormatters: _decimal,
                            decoration: const InputDecoration(
                              labelText: 'Paid Now (Rs)',
                              hintText: '0',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 8),
                          _totalRow('Previous Balance', rs(_prev)),
                          const Divider(),
                          _totalRow(
                            'Total Balance',
                            rs(_balance),
                            bold: true,
                            color: _balance > 0 ? AppColors.dangerDark : null,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _saving ? null : _generate,
                            icon: const Icon(Icons.receipt_long),
                            label: Text(
                              _saving ? 'Saving...' : 'Generate Invoice',
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _saving ? null : _reset,
                            child: const Text('Clear'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
