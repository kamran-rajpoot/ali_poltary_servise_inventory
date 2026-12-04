import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../core/format.dart';
import 'report_service.dart';

class ReportPdf {
  static pw.Widget _cell(
    String text, {
    bool bold = false,
    bool white = false,
    bool right = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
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

  static pw.Widget _table(
    List<String> heads,
    List<List<String>> rows,
    Map<int, pw.TableColumnWidth> widths, {
    Set<int> rightCols = const {},
  }) {
    return pw.Table(
      border: pw.TableBorder.all(width: 0.5, color: PdfColors.grey700),
      columnWidths: widths,
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.black),
          children: [
            for (var i = 0; i < heads.length; i++)
              _cell(
                heads[i],
                bold: true,
                white: true,
                right: rightCols.contains(i),
              ),
          ],
        ),
        for (final r in rows)
          pw.TableRow(
            children: [
              for (var i = 0; i < r.length; i++)
                _cell(r[i], right: rightCols.contains(i)),
            ],
          ),
      ],
    );
  }

  static pw.Widget _title(String t) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
    child: pw.Text(
      t,
      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
    ),
  );

  static Future<Uint8List> build(
    MonthlyReport r,
    String monthLabel,
    PdfPageFormat format,
  ) async {
    final doc = pw.Document(
      title: 'Monthly Report $monthLabel',
      author: 'Ali Poultry Service Burewala',
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(32),
        build: (ctx) => [
          pw.Text(
            'Ali Poultry Service Burewala',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Monthly Report - $monthLabel',
            style: const pw.TextStyle(fontSize: 12),
          ),
          pw.Text(
            'Printed on ${showDate(today())}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          _title('Summary'),
          _table(
            ['Item', 'Amount'],
            [
              ['Total Sales', rs(r.totalSales)],
              ['Number of Invoices', '${r.invoices}'],
              ['Payments Received', rs(r.payments)],
              ['Balance Added (sales minus payments)', rs(r.balanceAdded)],
            ],
            const {0: pw.FlexColumnWidth(3), 1: pw.FlexColumnWidth(2)},
            rightCols: {1},
          ),
          _title('Sales by Week'),
          _table(
            ['Week', 'Days', 'Sales'],
            [
              for (var i = 0; i < r.weekly.length; i++)
                ['Week ${i + 1}', r.weekLabel(i), rs(r.weekly[i])],
            ],
            const {
              0: pw.FlexColumnWidth(2),
              1: pw.FlexColumnWidth(2),
              2: pw.FlexColumnWidth(2),
            },
            rightCols: {2},
          ),
          _title('Top Customers'),
          r.topCustomers.isEmpty
              ? pw.Text(
                  'No sales in this month.',
                  style: const pw.TextStyle(fontSize: 10),
                )
              : _table(
                  ['Customer', 'Ref', 'Invoices', 'Sales'],
                  [
                    for (final c in r.topCustomers)
                      [c.name, c.ref, '${c.invoices}', rs(c.amount)],
                  ],
                  const {
                    0: pw.FlexColumnWidth(4),
                    1: pw.FlexColumnWidth(1.5),
                    2: pw.FlexColumnWidth(1.5),
                    3: pw.FlexColumnWidth(2),
                  },
                  rightCols: {2, 3},
                ),
          _title('Top Products'),
          r.topProducts.isEmpty
              ? pw.Text(
                  'No sales in this month.',
                  style: const pw.TextStyle(fontSize: 10),
                )
              : _table(
                  ['Product', 'Packing', 'Qty Sold', 'Sales'],
                  [
                    for (final p in r.topProducts)
                      [p.name, p.packing, qty(p.qty), rs(p.amount)],
                  ],
                  const {
                    0: pw.FlexColumnWidth(4),
                    1: pw.FlexColumnWidth(2),
                    2: pw.FlexColumnWidth(1.5),
                    3: pw.FlexColumnWidth(2),
                  },
                  rightCols: {2, 3},
                ),
        ],
      ),
    );

    return doc.save();
  }
}
