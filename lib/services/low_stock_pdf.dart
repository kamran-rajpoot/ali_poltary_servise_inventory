import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../core/format.dart';

class LowStockPdf {
  static pw.Widget _cell(
    String text, {
    bool bold = false,
    bool white = false,
    bool right = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      child: pw.Text(
        text,
        textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: white ? PdfColors.white : PdfColors.black,
        ),
      ),
    );
  }

  static Future<Uint8List> build(
    List<Map<String, Object?>> rows,
    PdfPageFormat format,
  ) async {
    final doc = pw.Document(
      title: 'Low Stock List',
      author: 'Ali Poultry Service Burewala',
    );

    final tableRows = <pw.TableRow>[
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(color: PdfColors.black),
        children: [
          _cell('#', bold: true, white: true),
          _cell('Product Name', bold: true, white: true),
          _cell('Category', bold: true, white: true),
          _cell('Packing', bold: true, white: true),
          _cell('Stock', bold: true, white: true, right: true),
          _cell('Low Limit', bold: true, white: true, right: true),
          _cell('Status', bold: true, white: true),
          _cell('Order Qty', bold: true, white: true),
        ],
      ),
      for (var i = 0; i < rows.length; i++)
        pw.TableRow(
          children: [
            _cell('${i + 1}'),
            _cell('${rows[i]['name']}'),
            _cell('${rows[i]['category'] ?? ''}'),
            _cell('${rows[i]['packing'] ?? ''}'),
            _cell(qty(rows[i]['stock_qty'] as num), right: true),
            _cell(qty(rows[i]['low_stock_limit'] as num), right: true),
            _cell(
              (rows[i]['stock_qty'] as num) <= 0 ? 'Out of Stock' : 'Low',
              bold: true,
            ),
            _cell(' '),
          ],
        ),
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          pw.Text(
            'Ali Poultry Service Burewala',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Low Stock List   |   ${showDate(today())}',
            style: const pw.TextStyle(fontSize: 11),
          ),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey700),
            columnWidths: const {
              0: pw.FixedColumnWidth(26),
              1: pw.FlexColumnWidth(4),
              2: pw.FlexColumnWidth(2),
              3: pw.FlexColumnWidth(2),
              4: pw.FlexColumnWidth(1.4),
              5: pw.FlexColumnWidth(1.6),
              6: pw.FlexColumnWidth(2),
              7: pw.FlexColumnWidth(2),
            },
            children: tableRows,
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            '${rows.length} item(s) need attention.',
            style: const pw.TextStyle(fontSize: 10),
          ),
        ],
      ),
    );

    return doc.save();
  }
}
