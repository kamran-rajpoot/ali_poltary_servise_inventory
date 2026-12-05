import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/supplier.dart';
import '../services/pdf_files.dart';
import '../services/supplier_service.dart';
import '../services/supplier_statement_pdf.dart';

/// Opens the statement screen of one supplier.
Future<void> openSupplierStatement(BuildContext context, int supplierId) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => SupplierStatementPage(supplierId: supplierId),
    ),
  );
}

class SupplierStatementPage extends StatefulWidget {
  final int supplierId;
  const SupplierStatementPage({super.key, required this.supplierId});

  @override
  State<SupplierStatementPage> createState() => _SupplierStatementPageState();
}

class _SupplierStatementPageState extends State<SupplierStatementPage> {
  static const _presets = [
    'This Month',
    'Last Month',
    'Last 3 Months',
    'This Year',
    'All Time',
  ];

  late DateTime _from;
  late DateTime _to;
  String _preset = 'This Month';
  SupplierStatementData? _d;
  int _version = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _from = DateTime(now.year, now.month, 1);
    _to = DateTime(now.year, now.month, now.day);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final d = await SupplierService.statement(
      widget.supplierId,
      isoDate(_from),
      isoDate(_to),
    );
    if (!mounted) return;
    setState(() {
      _d = d;
      _version++;
      _loading = false;
    });
  }

  void _applyPreset(String p) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    late DateTime f;
    late DateTime t;
    switch (p) {
      case 'This Month':
        f = DateTime(now.year, now.month, 1);
        t = today;
        break;
      case 'Last Month':
        f = DateTime(now.year, now.month - 1, 1);
        t = DateTime(now.year, now.month, 0); // last day of the previous month
        break;
      case 'Last 3 Months':
        f = DateTime(now.year, now.month - 2, 1);
        t = today;
        break;
      case 'This Year':
        f = DateTime(now.year, 1, 1);
        t = today;
        break;
      default: // All Time
        f = DateTime(2000, 1, 1);
        t = today;
    }
    setState(() {
      _from = f;
      _to = t;
      _preset = p;
    });
    _load();
  }

  Future<void> _pick(bool isFrom) async {
    final d = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d == null) return;
    setState(() {
      if (isFrom) {
        _from = d;
        if (_to.isBefore(d)) _to = d;
      } else {
        _to = d;
        if (_from.isAfter(d)) _from = d;
      }
      _preset = 'Custom';
    });
    _load();
  }

  String _fileName(SupplierStatementData d) {
    final n = d.supplier.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-');
    return 'Supplier-Statement-$n-${d.from}_to_${d.to}';
  }

  Future<void> _print() async {
    final d = _d;
    if (d == null) return;
    await Printing.layoutPdf(
      name: _fileName(d),
      format: PdfPageFormat.a4,
      onLayout: (f) => SupplierStatementPdf.build(d, f),
    );
  }

  Future<void> _download() async {
    final d = _d;
    if (d == null) return;
    final bytes = await SupplierStatementPdf.build(d, PdfPageFormat.a4);
    final path = await savePdfBytes('Statements', '${_fileName(d)}.pdf', bytes);
    if (mounted) showPdfSaved(context, path);
  }

  Widget _stat(String label, String value, {Color? color}) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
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
                    fontSize: 19,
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
    final d = _d;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          d == null ? 'Supplier Statement' : 'Statement: ${d.supplier.name}',
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: d == null ? null : _download,
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('Download PDF'),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: d == null ? null : _print,
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print'),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _pick(true),
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text('From: ${showDate(isoDate(_from))}'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _pick(false),
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text('To: ${showDate(isoDate(_to))}'),
                    ),
                    const SizedBox(width: 8),
                    for (final p in _presets)
                      ChoiceChip(
                        label: Text(p),
                        selected: _preset == p,
                        onSelected: (_) => _applyPreset(p),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (d != null)
              Row(
                children: [
                  _stat('Balance brought forward', rs(d.broughtForward)),
                  const SizedBox(width: 10),
                  _stat('Total Purchased', rs(d.totalPurchased)),
                  const SizedBox(width: 10),
                  _stat('Total Paid', rs(d.totalPaid)),
                  const SizedBox(width: 10),
                  _stat(
                    'Balance Payable',
                    rs(d.closingBalance),
                    color: d.closingBalance > 0 ? AppColors.dangerDark : null,
                  ),
                ],
              ),
            const SizedBox(height: 10),
            Expanded(
              child: _loading || d == null
                  ? const Center(child: CircularProgressIndicator())
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: PdfPreview(
                        key: ValueKey(_version),
                        build: (f) => SupplierStatementPdf.build(d, f),
                        initialPageFormat: PdfPageFormat.a4,
                        useActions: false,
                        canChangePageFormat: false,
                        canChangeOrientation: false,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
