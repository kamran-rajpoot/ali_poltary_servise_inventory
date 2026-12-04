import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../core/theme.dart';
import '../models/invoice_data.dart';
import '../services/invoice_data_service.dart';
import '../services/invoice_pdf.dart';

/// Opens the full-screen invoice preview (Print and Download PDF buttons).
Future<void> openInvoicePreview(BuildContext context, String invoiceNo) {
  return Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => InvoicePreviewPage(invoiceNo: invoiceNo)),
  );
}

/// Saves the invoice PDF in Documents\APS Inventory\Invoices and returns its path.
Future<String> _savePdf(InvoiceData d, PdfPageFormat format) async {
  final dir = await getApplicationDocumentsDirectory();
  final folder = Directory(p.join(dir.path, 'APS Inventory', 'Invoices'));
  await folder.create(recursive: true);
  final file = File(p.join(folder.path, 'Invoice-${d.invoiceNo}.pdf'));
  await file.writeAsBytes(await InvoicePdf.build(d, format));
  return file.path;
}

void _showSaved(BuildContext context, String path) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('PDF saved: $path'),
        duration: const Duration(seconds: 10),
        action: SnackBarAction(
          label: 'Show in folder',
          onPressed: () => Process.run('explorer.exe', ['/select,', path]),
        ),
      ),
    );
}

/// Saves the PDF straight away (used by the PDF button on the Customer Record).
Future<void> downloadInvoicePdf(
  BuildContext context,
  String invoiceNo, {
  PdfPageFormat format = PdfPageFormat.a4,
}) async {
  final d = await InvoiceDataService.load(invoiceNo);
  if (!context.mounted) return;
  if (d == null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Invoice not found')));
    return;
  }
  final path = await _savePdf(d, format);
  if (!context.mounted) return;
  _showSaved(context, path);
}

class InvoicePreviewPage extends StatefulWidget {
  final String invoiceNo;
  const InvoicePreviewPage({super.key, required this.invoiceNo});

  @override
  State<InvoicePreviewPage> createState() => _InvoicePreviewPageState();
}

class _InvoicePreviewPageState extends State<InvoicePreviewPage> {
  InvoiceData? _data;
  bool _loading = true;
  bool _a5 = false;

  PdfPageFormat get _format => _a5 ? PdfPageFormat.a5 : PdfPageFormat.a4;

  @override
  void initState() {
    super.initState();
    InvoiceDataService.load(widget.invoiceNo).then((d) {
      if (mounted) {
        setState(() {
          _data = d;
          _loading = false;
        });
      }
    });
  }

  Future<void> _print() async {
    final d = _data!;
    await Printing.layoutPdf(
      name: 'Invoice-${d.invoiceNo}.pdf',
      format: _format,
      dynamicLayout: false,
      onLayout: (_) => InvoicePdf.build(d, _format),
    );
  }

  Future<void> _download() async {
    final path = await _savePdf(_data!, _format);
    if (mounted) _showSaved(context, path);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Invoice ${widget.invoiceNo}'),
        actions: [
          if (_data != null) ...[
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('A4')),
                ButtonSegment(value: true, label: Text('A5 (half page)')),
              ],
              selected: {_a5},
              onSelectionChanged: (s) => setState(() => _a5 = s.first),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: _download,
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('Download PDF'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _print,
              icon: const Icon(Icons.print, size: 18),
              label: const Text('Print'),
            ),
            const SizedBox(width: 16),
          ],
        ],
      ),
      backgroundColor: AppColors.background,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _data == null
          ? const Center(child: Text('Invoice not found.'))
          : PdfPreview(
              key: ValueKey(_a5),
              build: (_) => InvoicePdf.build(_data!, _format),
              initialPageFormat: _format,
              useActions: false,
            ),
    );
  }
}
