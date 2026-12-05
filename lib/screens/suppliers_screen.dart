import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/supplier.dart';
import '../services/supplier_service.dart';
import 'supplier_record_screen.dart';

class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<SupplierRow> _rows = [];
  int _total = 0;
  bool _loading = true;
  int? _openId; // when set, the supplier record is shown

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
    final rows = await SupplierService.search(_search.text);
    final total = await SupplierService.count();
    if (!mounted) return;
    setState(() {
      _rows = rows;
      _total = total;
      _loading = false;
    });
  }

  Future<void> _add() async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const SupplierFormDialog(),
    );
    if (saved == true) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Supplier added')));
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_openId != null) {
      return SupplierRecordScreen(
        supplierId: _openId!,
        onBack: () {
          setState(() => _openId = null);
          _load();
        },
      );
    }
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Suppliers',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const Text(
            'Companies and sellers you buy from. Click a name to open the full record.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                    hintText: 'Search by name or phone',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: _onSearchChanged,
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.add_business_outlined),
                label: const Text('Add New Supplier'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Card(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _rows.isEmpty
                  ? Center(
                      child: Text(
                        _total == 0
                            ? 'No suppliers yet. They are added automatically when you save a purchase, or click "Add New Supplier".'
                            : 'No suppliers match your search.',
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
                                DataColumn(label: Text('Supplier Name')),
                                DataColumn(label: Text('Phone')),
                                DataColumn(
                                  label: Text('Purchased'),
                                  numeric: true,
                                ),
                                DataColumn(label: Text('Paid'), numeric: true),
                                DataColumn(
                                  label: Text('Balance Payable'),
                                  numeric: true,
                                ),
                              ],
                              rows: [
                                for (final r in _rows)
                                  DataRow(
                                    cells: [
                                      DataCell(
                                        TextButton(
                                          style: TextButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                            alignment: Alignment.centerLeft,
                                          ),
                                          onPressed: () => setState(
                                            () => _openId = r.supplier.id,
                                          ),
                                          child: Text(r.supplier.name),
                                        ),
                                      ),
                                      DataCell(Text(r.supplier.phone)),
                                      DataCell(Text(rs(r.purchased))),
                                      DataCell(Text(rs(r.paid))),
                                      DataCell(
                                        Text(
                                          rs(r.balance),
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: r.balance > 0
                                                ? AppColors.dangerDark
                                                : null,
                                          ),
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
              _total > _rows.length
                  ? 'Showing ${_rows.length} of $_total suppliers. Use search to find others.'
                  : 'Purchased includes the opening balance. Balance Payable is what you still owe. $_total supplier(s)',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Add / Edit supplier popup.
class SupplierFormDialog extends StatefulWidget {
  final Supplier? supplier;
  const SupplierFormDialog({super.key, this.supplier});

  @override
  State<SupplierFormDialog> createState() => _SupplierFormDialogState();
}

class _SupplierFormDialogState extends State<SupplierFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _opening;
  String? _error;
  bool _saving = false;

  static String _s(double v) =>
      v == v.truncateToDouble() ? v.toInt().toString() : v.toString();

  @override
  void initState() {
    super.initState();
    final s = widget.supplier;
    _name = TextEditingController(text: s?.name ?? '');
    _phone = TextEditingController(text: s?.phone ?? '');
    _address = TextEditingController(text: s?.address ?? '');
    _opening = TextEditingController(
      text: s == null ? '0' : _s(s.openingBalance),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _opening.dispose();
    super.dispose();
  }

  String _duplicateMessage(String name) =>
      'A supplier named "$name" already exists. Each supplier needs a different name '
      '(for example add the town: "$name - Lahore").';

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final old = widget.supplier;
    final name = SupplierService.cleanName(_name.text);

    if (await SupplierService.nameExists(name, excludeId: old?.id)) {
      setState(() {
        _saving = false;
        _error = _duplicateMessage(name);
      });
      return;
    }
    final s = Supplier(
      id: old?.id,
      name: name,
      phone: _phone.text.trim(),
      address: _address.text.trim(),
      notes: old?.notes ?? '',
      openingBalance: round2(
        double.parse(_opening.text.trim().replaceAll(',', '')),
      ),
      createdAt: old?.createdAt ?? today(),
    );
    try {
      if (old == null) {
        await SupplierService.add(s);
      } else {
        await SupplierService.update(s);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString().contains('UNIQUE')
              ? _duplicateMessage(name)
              : 'The supplier could not be saved. $e';
        });
      }
      return;
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.supplier == null ? 'Add New Supplier' : 'Edit Supplier',
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Supplier / Company Name',
                    helperText:
                        'Must be unique. The supplier record is opened by this name.',
                  ),
                  validator: (v) => SupplierService.cleanName(v ?? '').isEmpty
                      ? 'Enter a supplier name'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone,
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _address,
                  decoration: const InputDecoration(labelText: 'Address'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _opening,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Opening Balance (Rs)',
                    helperText:
                        'What you already owe this supplier before using this software. Use a minus sign (-) if you paid them in advance.',
                    helperMaxLines: 2,
                  ),
                  validator: (v) {
                    final n = double.tryParse(
                      (v ?? '').trim().replaceAll(',', ''),
                    );
                    return n == null ? 'Enter a number' : null;
                  },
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
