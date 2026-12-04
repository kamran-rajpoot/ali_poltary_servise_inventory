import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../db/database.dart';
import '../services/app_state.dart';
import '../services/low_stock_pdf.dart';
import '../services/pdf_files.dart';

class LowStockScreen extends StatefulWidget {
  const LowStockScreen({super.key});

  @override
  State<LowStockScreen> createState() => _LowStockScreenState();
}

class _LowStockScreenState extends State<LowStockScreen> {
  List<Map<String, Object?>> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await AppDatabase.lowStockProducts();
    lowStockCount.value = rows.length;
    if (!mounted) return;
    setState(() {
      _rows = rows;
      _loading = false;
    });
  }

  Future<void> _print() async {
    await Printing.layoutPdf(
      name: 'Low-Stock-List.pdf',
      format: PdfPageFormat.a4,
      onLayout: (f) => LowStockPdf.build(_rows, f),
    );
  }

  Future<void> _download() async {
    final bytes = await LowStockPdf.build(_rows, PdfPageFormat.a4);
    final path = await savePdfBytes(
      'Reports',
      'Low-Stock-${today()}.pdf',
      bytes,
    );
    if (mounted) showPdfSaved(context, path);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Low Stock',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _load,
                icon: const Icon(Icons.refresh),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _rows.isEmpty ? null : _download,
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('Download PDF'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _rows.isEmpty ? null : _print,
                icon: const Icon(Icons.print, size: 18),
                label: const Text('Print List'),
              ),
            ],
          ),
          const Text(
            'Products at or below their low-stock limit',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Card(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _rows.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle_outline,
                            size: 40,
                            color: Color(0xFF2B8A3E),
                          ),
                          SizedBox(height: 8),
                          Text('All products have enough stock.'),
                        ],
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
                                DataColumn(label: Text('Stock'), numeric: true),
                                DataColumn(
                                  label: Text('Low Limit'),
                                  numeric: true,
                                ),
                                DataColumn(label: Text('Status')),
                              ],
                              rows: [
                                for (final r in _rows)
                                  DataRow(
                                    cells: [
                                      DataCell(Text('${r['name']}')),
                                      DataCell(Text('${r['category'] ?? ''}')),
                                      DataCell(Text('${r['packing'] ?? ''}')),
                                      DataCell(
                                        Text(qty(r['stock_qty'] as num)),
                                      ),
                                      DataCell(
                                        Text(qty(r['low_stock_limit'] as num)),
                                      ),
                                      DataCell(
                                        Text(
                                          (r['stock_qty'] as num) <= 0
                                              ? 'Out of Stock'
                                              : 'Low',
                                          style: const TextStyle(
                                            color: AppColors.dangerDark,
                                            fontWeight: FontWeight.bold,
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
              _rows.isEmpty
                  ? ''
                  : '${_rows.length} item(s), lowest stock first. Add stock from Purchases or edit the product.',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
