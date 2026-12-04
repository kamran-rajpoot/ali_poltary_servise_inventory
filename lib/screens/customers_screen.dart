import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/customer.dart';
import '../services/customer_service.dart';
import 'customer_record_screen.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<CustomerRow> _rows = [];
  int _total = 0;
  bool _loading = true;
  int? _openId; // when set, the Customer Record screen is shown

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
    final rows = await CustomerService.search(_search.text);
    final total = await CustomerService.count();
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
      builder: (_) => const CustomerFormDialog(),
    );
    if (saved == true) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Customer added')));
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_openId != null) {
      return CustomerRecordScreen(
        customerId: _openId!,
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
            'Customers',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                    hintText: 'Search by name, ref or phone',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: _onSearchChanged,
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.person_add_alt),
                label: const Text('Add New Customer'),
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
                            ? 'No customers yet. Click "Add New Customer".'
                            : 'No customers match your search.',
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
                                DataColumn(label: Text('Customer Name')),
                                DataColumn(label: Text('Ref')),
                                DataColumn(label: Text('Debit'), numeric: true),
                                DataColumn(
                                  label: Text('Credit'),
                                  numeric: true,
                                ),
                                DataColumn(
                                  label: Text('Total Balance'),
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
                                            () => _openId = r.customer.id,
                                          ),
                                          child: Text(r.customer.name),
                                        ),
                                      ),
                                      DataCell(Text(r.customer.ref)),
                                      DataCell(Text(rs(r.debit))),
                                      DataCell(Text(rs(r.credit))),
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
                  ? 'Showing ${_rows.length} of $_total customers. Use search to find others.'
                  : 'Click a customer name to open the full record. $_total customer(s)',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Add / Edit customer popup.
class CustomerFormDialog extends StatefulWidget {
  final Customer? customer;
  const CustomerFormDialog({super.key, this.customer});

  @override
  State<CustomerFormDialog> createState() => _CustomerFormDialogState();
}

class _CustomerFormDialogState extends State<CustomerFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _ref;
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
    final c = widget.customer;
    _name = TextEditingController(text: c?.name ?? '');
    _ref = TextEditingController(text: c?.ref ?? '');
    _phone = TextEditingController(text: c?.phone ?? '');
    _address = TextEditingController(text: c?.address ?? '');
    _opening = TextEditingController(
      text: c == null ? '0' : _s(c.openingBalance),
    );
    if (c == null) {
      CustomerService.nextRef().then((r) {
        if (mounted && _ref.text.isEmpty) _ref.text = r;
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _ref.dispose();
    _phone.dispose();
    _address.dispose();
    _opening.dispose();
    super.dispose();
  }

  String _duplicateMessage(String name) =>
      'A customer named "$name" already exists. Each customer needs a different name. '
      'To tell two customers apart, add something to the name (for example the town: "$name - Burewala").';

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final old = widget.customer;
    final name = CustomerService.cleanName(_name.text);
    final ref = _ref.text.trim();

    if (await CustomerService.nameExists(name, excludeId: old?.id)) {
      setState(() {
        _saving = false;
        _error = _duplicateMessage(name);
      });
      return;
    }
    if (ref.isNotEmpty &&
        await CustomerService.refExists(ref, excludeId: old?.id)) {
      setState(() {
        _saving = false;
        _error = 'This Ref is already used by another customer.';
      });
      return;
    }
    final c = Customer(
      id: old?.id,
      name: name,
      ref: ref,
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
        await CustomerService.add(c);
      } else {
        await CustomerService.update(c);
      }
    } catch (e) {
      // The database also refuses a duplicate name (safety net)
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString().contains('UNIQUE')
              ? _duplicateMessage(name)
              : 'The customer could not be saved. $e';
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
        widget.customer == null ? 'Add New Customer' : 'Edit Customer',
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
                    labelText: 'Customer Name (M/S)',
                    helperText:
                        'Must be unique. The customer record is opened by this name.',
                  ),
                  validator: (v) => CustomerService.cleanName(v ?? '').isEmpty
                      ? 'Enter a customer name'
                      : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _ref,
                        decoration: const InputDecoration(labelText: 'Ref'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _phone,
                        decoration: const InputDecoration(labelText: 'Phone'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _address,
                  decoration: const InputDecoration(labelText: 'Address'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _opening,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Opening Balance (Rs)',
                    helperText:
                        'Old amount this customer already owes before using this software',
                  ),
                  validator: (v) {
                    final n = double.tryParse(
                      (v ?? '').trim().replaceAll(',', ''),
                    );
                    return (n == null || n < 0) ? 'Enter a number' : null;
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
