import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../services/pdf_files.dart';
import '../services/report_pdf.dart';
import '../services/report_service.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _month = DateFormat('yyyy-MM').format(DateTime.now());
  List<String> _months = [];
  MonthlyReport? _r;
  final _compact = NumberFormat.compact();

  @override
  void initState() {
    super.initState();
    _load();
  }

  static String _label(String m) =>
      DateFormat('MMMM yyyy').format(DateTime.parse('$m-01'));

  Future<void> _load() async {
    final months = {...await ReportService.months()};
    months.add(DateFormat('yyyy-MM').format(DateTime.now()));
    months.add(_month);
    final sorted = months.toList()..sort((a, b) => b.compareTo(a));
    final r = await ReportService.load(_month);
    if (!mounted) return;
    setState(() {
      _months = sorted;
      _r = r;
    });
  }

  Future<void> _print() async {
    final r = _r!;
    await Printing.layoutPdf(
      name: 'Monthly-Report-$_month.pdf',
      format: PdfPageFormat.a4,
      onLayout: (f) => ReportPdf.build(r, _label(_month), f),
    );
  }

  Future<void> _savePdf() async {
    final r = _r!;
    final bytes = await ReportPdf.build(r, _label(_month), PdfPageFormat.a4);
    final path = await savePdfBytes(
      'Reports',
      'Monthly-Report-$_month.pdf',
      bytes,
    );
    if (mounted) showPdfSaved(context, path);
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

  Widget _chart(MonthlyReport r) {
    final maxV = r.weekly.fold<double>(0, (m, v) => v > m ? v : m);
    return SizedBox(
      height: 190,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < r.weekly.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      r.weekly[i] == 0 ? '-' : _compact.format(r.weekly[i]),
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: maxV == 0
                          ? 2
                          : (120 * r.weekly[i] / maxV).clamp(2, 120).toDouble(),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'W${i + 1}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      r.weekLabel(i),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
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

  Widget _chartCard(MonthlyReport r) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sales by Week',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const Divider(),
            Expanded(
              child: r.totalSales == 0
                  ? const Center(child: Text('No sales in this month.'))
                  : Center(child: _chart(r)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _listCard(String title, List<Widget> rows, String emptyText) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const Divider(),
            Expanded(
              child: rows.isEmpty
                  ? Center(child: Text(emptyText))
                  : ListView(children: rows),
            ),
          ],
        ),
      ),
    );
  }

  Widget _customersCard(MonthlyReport r) {
    return _listCard('Top Customers', [
      for (final c in r.topCustomers)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(c.name, overflow: TextOverflow.ellipsis),
          subtitle: Text('${c.invoices} invoice(s)'),
          trailing: Text(
            rs(c.amount),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
    ], 'No sales in this month.');
  }

  Widget _productsCard(MonthlyReport r) {
    return _listCard('Top Products', [
      for (final p in r.topProducts)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(p.name, overflow: TextOverflow.ellipsis),
          subtitle: Text('${qty(p.qty)} sold'),
          trailing: Text(
            rs(p.amount),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
    ], 'No sales in this month.');
  }

  /// Wide window: chart, customers and products side by side (4 : 3 : 3).
  /// Narrow window: chart on top, the two lists below it.
  Widget _lower(MonthlyReport r) {
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 950) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 4, child: _chartCard(r)),
              const SizedBox(width: 12),
              Expanded(flex: 3, child: _customersCard(r)),
              const SizedBox(width: 12),
              Expanded(flex: 3, child: _productsCard(r)),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 3, child: _chartCard(r)),
            const SizedBox(height: 12),
            Expanded(
              flex: 4,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _customersCard(r)),
                  const SizedBox(width: 12),
                  Expanded(child: _productsCard(r)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    if (r == null) return const Center(child: CircularProgressIndicator());
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Monthly Report',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.black38),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: DropdownButton<String>(
                  value: _month,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final m in _months)
                      DropdownMenuItem(value: m, child: Text(_label(m))),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      _month = v;
                      _r = null;
                    });
                    _load();
                  },
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _load,
                icon: const Icon(Icons.refresh),
              ),
              const SizedBox(width: 4),
              OutlinedButton.icon(
                onPressed: _savePdf,
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('Save PDF'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _print,
                icon: const Icon(Icons.print, size: 18),
                label: const Text('Print'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _stat('Total Sales', rs(r.totalSales)),
              const SizedBox(width: 12),
              _stat('Payments Received', rs(r.payments)),
              const SizedBox(width: 12),
              _stat(
                'Balance Added',
                rs(r.balanceAdded),
                color: r.balanceAdded > 0 ? AppColors.dangerDark : null,
              ),
              const SizedBox(width: 12),
              _stat('Invoices', '${r.invoices}'),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(child: _lower(r)),
        ],
      ),
    );
  }
}
