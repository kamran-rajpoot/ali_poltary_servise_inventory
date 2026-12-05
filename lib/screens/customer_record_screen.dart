import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../db/database.dart';
import '../models/customer.dart';
import '../services/customer_service.dart';
import 'customer_statement_page.dart';
import 'customers_screen.dart';
import 'invoice_preview_page.dart';

class CustomerRecordScreen extends StatefulWidget {
  final int customerId;
  final VoidCallback onBack;
  const CustomerRecordScreen({
    super.key,
    required this.customerId,
    required this.onBack,
  });

  @override
  State<CustomerRecordScreen> createState() => _CustomerRecordScreenState();
}

class _CustomerRecordScreenState extends State<CustomerRecordScreen> {
  Customer? _customer;
  List<LedgerEntry> _entries = [];
  double _purchased = 0;
  double _paid = 0;
  double _balance = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await CustomerService.get(widget.customerId);
    final t = await AppDatabase.customerTotals(widget.customerId);
    final entries = await CustomerService.ledger(widget.customerId);
    if (!mounted) return;
    setState(() {
      _customer = c;
      _entries = entries;
      _purchased = t['debit']! - c.openingBalance;
      _paid = t['credit']!;
      _balance = t['balance']!;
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
      builder: (_) => CustomerFormDialog(customer: _customer),
    );
    if (saved == true) {
      _toast('Customer updated');
      _load();
    }
  }

  Future<void> _receivePayment() async {
    final amount = await showDialog<double>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ReceivePaymentDialog(
        customerId: widget.customerId,
        balance: _balance,
      ),
    );
    if (amount != null) {
      _toast('Payment of ${rs(amount)} received');
      _load();
    }
  }

  Widget _cell(
    String text,
    int flex, {
    bool right = false,
    bool bold = false,
    Color? color,
  }) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        textAlign: right ? TextAlign.right : TextAlign.left,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          color: color,
        ),
      ),
    );
  }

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
              Text(
                value,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Print and PDF buttons, shown only on Purchase (invoice) rows.
  Widget _invoiceButtons(LedgerEntry e) {
    if (e.purchased <= 0 || e.invoiceNo.isEmpty) {
      return const SizedBox(width: 170);
    }
    return SizedBox(
      width: 170,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          OutlinedButton(
            onPressed: () => openInvoicePreview(context, e.invoiceNo),
            child: const Text('Print'),
          ),
          const SizedBox(width: 6),
          OutlinedButton(
            onPressed: () => downloadInvoicePdf(context, e.invoiceNo),
            child: const Text('PDF'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _customer == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final c = _customer!;
    final info = [c.phone, c.address].where((s) => s.isNotEmpty).join('  |  ');
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back to customers',
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${c.name}  ${c.ref.isEmpty ? '' : '(${c.ref})'}',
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
                    openCustomerStatement(context, widget.customerId),
                icon: const Icon(Icons.description_outlined, size: 18),
                label: const Text('Print Statement'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _receivePayment,
                icon: const Icon(Icons.payments_outlined, size: 18),
                label: const Text('Receive Payment'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _stat('Total Purchased', rs(_purchased)),
              const SizedBox(width: 12),
              _stat('Total Paid', rs(_paid)),
              const SizedBox(width: 12),
              _stat(
                'Balance Due',
                rs(_balance),
                color: _balance > 0 ? AppColors.dangerDark : null,
              ),
            ],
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
                        _cell('Description', 4, bold: true),
                        _cell('Invoice #', 2, bold: true),
                        _cell('Purchased', 2, right: true, bold: true),
                        _cell('Paid', 2, right: true, bold: true),
                        _cell('Balance', 2, right: true, bold: true),
                        const SizedBox(width: 170),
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
                                    _cell(e.description, 4),
                                    _cell(
                                      e.invoiceNo.isEmpty ? '-' : e.invoiceNo,
                                      2,
                                    ),
                                    _cell(
                                      e.purchased == 0 ? '-' : rs(e.purchased),
                                      2,
                                      right: true,
                                    ),
                                    _cell(
                                      e.paid == 0 ? '-' : rs(e.paid),
                                      2,
                                      right: true,
                                    ),
                                    _cell(
                                      rs(e.balance),
                                      2,
                                      right: true,
                                      bold: true,
                                    ),
                                    _invoiceButtons(e),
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

class ReceivePaymentDialog extends StatefulWidget {
  final int customerId;
  final double balance;
  const ReceivePaymentDialog({
    super.key,
    required this.customerId,
    required this.balance,
  });

  @override
  State<ReceivePaymentDialog> createState() => _ReceivePaymentDialogState();
}

class _ReceivePaymentDialogState extends State<ReceivePaymentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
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

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final amount = round2(
      double.parse(_amount.text.trim().replaceAll(',', '')),
    );
    if (amount > widget.balance) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Amount is more than the balance'),
          content: Text(
            'Balance due is ${rs(widget.balance)} but you entered ${rs(amount)}. '
            'The extra amount will be kept as an advance (negative balance). Continue?',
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
      if (ok != true) return;
    }
    setState(() => _saving = true);
    await CustomerService.addPayment(
      widget.customerId,
      isoDate(_date),
      amount,
      _note.text.trim(),
    );
    if (mounted) Navigator.pop(context, amount);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Receive Payment'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Balance due: ${rs(widget.balance)}',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amount,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Amount received (Rs)',
                ),
                validator: (v) {
                  final n = double.tryParse(
                    (v ?? '').trim().replaceAll(',', ''),
                  );
                  return (n == null || n <= 0)
                      ? 'Enter an amount greater than 0'
                      : null;
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today, size: 16),
                label: Text('Date: ${showDate(isoDate(_date))}'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _note,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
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
          child: const Text('Save Payment'),
        ),
      ],
    );
  }
}
