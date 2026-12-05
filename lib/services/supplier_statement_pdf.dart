import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../core/format.dart';
import '../models/supplier.dart';

class SupplierStatementPdf {
  static const _line = PdfColors.grey700;

  // The logo is read once from assets/images/logo.png
  static Uint8List? _logoBytes;
  static bool _logoTried = false;

  static Future<pw.ImageProvider?> _loadLogo() async {
    if (!_logoTried) {
      _logoTried = true;
      try {
        final data = await rootBundle.load('assets/images/logo.png');
        _logoBytes = data.buffer.asUint8List();
      } catch (_) {
        _logoBytes = null; // no logo file: a black "APS" circle is used
      }
    }
    return _logoBytes == null ? null : pw.MemoryImage(_logoBytes!);
  }

  static pw.Widget _cell(
    String text, {
    bool right = false,
    bool bold = false,
    bool white = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: pw.Text(
        text,
        textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: white ? PdfColors.white : PdfColors.black,
        ),
      ),
    );
  }

  static pw.Widget _sumLine(
    String label,
    String value, {
    bool bold = false,
    bool small = false,
  }) {
    final style = pw.TextStyle(
      fontSize: bold ? 12 : (small ? 9 : 10),
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: style),
          pw.Text(value, style: style),
        ],
      ),
    );
  }

  static pw.Widget _infoLine(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 56,
            child: pw.Text(
              '$label:',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value.isEmpty ? '-' : value,
              style: const pw.TextStyle(fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }

  static Future<Uint8List> build(
    SupplierStatementData d,
    PdfPageFormat format,
  ) async {
    final doc = pw.Document(
      title: 'Supplier Statement - ${d.supplier.name}',
      author: 'Ali Poultry Service Burewala',
    );

    final logo = await _loadLogo();
    final logoWidget = logo != null
        ? pw.Container(
            width: 56,
            height: 56,
            child: pw.Image(logo, fit: pw.BoxFit.contain),
          )
        : pw.Container(
            width: 44,
            height: 44,
            alignment: pw.Alignment.center,
            decoration: const pw.BoxDecoration(
              color: PdfColors.black,
              shape: pw.BoxShape.circle,
            ),
            child: pw.Text(
              'APS',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          );

    final header = pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        logoWidget,
        pw.SizedBox(width: 12),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Ali Poultry Service Burewala',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                'CEO: Malik Jamal',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text('0301-8097976', style: const pw.TextStyle(fontSize: 10)),
              pw.SizedBox(height: 6),
              pw.Container(
                color: PdfColors.black,
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                child: pw.Text(
                  'SUPPLIER STATEMENT',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              'Period',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(
              '${showDate(d.from)}  to  ${showDate(d.to)}',
              style: const pw.TextStyle(fontSize: 11),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Printed on ${showDate(today())}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
          ],
        ),
      ],
    );

    final s = d.supplier;
    final supplierBox = pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(width: 0.5, color: _line),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _infoLine('Supplier', s.name),
          _infoLine('Phone', s.phone),
          _infoLine('Address', s.address),
        ],
      ),
    );

    // Columns: Date | Description | Qty | Rate | Bill No | Purchased | Paid | Balance
    pw.TableRow blank(String text) => pw.TableRow(
      children: [_cell(''), _cell(text), for (var i = 0; i < 6; i++) _cell('')],
    );

    final rows = <pw.TableRow>[
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(color: PdfColors.black),
        children: [
          _cell('Date', bold: true, white: true),
          _cell('Description', bold: true, white: true),
          _cell('Qty', bold: true, white: true, right: true),
          _cell('Rate', bold: true, white: true, right: true),
          _cell('Bill No', bold: true, white: true),
          _cell('Purchased', bold: true, white: true, right: true),
          _cell('Paid', bold: true, white: true, right: true),
          _cell('Balance', bold: true, white: true, right: true),
        ],
      ),
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: [
          _cell(''),
          _cell('Balance brought forward', bold: true),
          _cell(''),
          _cell(''),
          _cell(''),
          _cell(''),
          _cell(''),
          _cell(qty(d.broughtForward), right: true, bold: true),
        ],
      ),
      for (final e in d.entries)
        pw.TableRow(
          children: [
            _cell(showDate(e.date)),
            _cell(e.description),
            _cell(e.qty == null ? '-' : qty(e.qty!), right: true),
            _cell(e.rate == null ? '-' : qty(e.rate!), right: true),
            _cell(e.billNo.isEmpty ? '-' : e.billNo),
            _cell(e.purchased == 0 ? '-' : qty(e.purchased), right: true),
            _cell(e.paid == 0 ? '-' : qty(e.paid), right: true),
            _cell(qty(e.balance), right: true),
          ],
        ),
      if (d.entries.isEmpty) blank('No transactions in this period.'),
    ];

    final table = pw.Table(
      border: pw.TableBorder.all(width: 0.5, color: _line),
      columnWidths: const {
        0: pw.FixedColumnWidth(54), // Date
        1: pw.FlexColumnWidth(3.6), // Description
        2: pw.FlexColumnWidth(1.0), // Qty
        3: pw.FlexColumnWidth(1.3), // Rate
        4: pw.FixedColumnWidth(42), // Bill No
        5: pw.FlexColumnWidth(1.6), // Purchased
        6: pw.FlexColumnWidth(1.6), // Paid
        7: pw.FlexColumnWidth(1.7), // Balance
      },
      children: rows,
    );

    final showCurrent = d.to.compareTo(today()) < 0;
    final summary = pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Container(
        width: 270,
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(width: 0.5, color: _line),
        ),
        child: pw.Column(
          children: [
            _sumLine('Balance brought forward', rs(d.broughtForward)),
            _sumLine('Total Purchased', rs(d.totalPurchased)),
            _sumLine('Total Paid', rs(d.totalPaid)),
            _sumLine('   paid in cash', rs(d.paidCash), small: true),
            _sumLine('   paid in goods', rs(d.paidGoods), small: true),
            pw.Divider(thickness: 0.5, color: _line),
            _sumLine(
              'Balance Payable (${showDate(d.to)})',
              rs(d.closingBalance),
              bold: true,
            ),
            if (showCurrent) ...[
              pw.SizedBox(height: 4),
              _sumLine('Balance payable today', rs(d.currentBalance)),
            ],
          ],
        ),
      ),
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(28),
        footer: (ctx) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Ali Poultry Service Burewala  |  Chungi No. 5 Burewala',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
            pw.Text(
              'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
          ],
        ),
        build: (ctx) => [
          header,
          pw.SizedBox(height: 12),
          supplierBox,
          pw.SizedBox(height: 12),
          table,
          pw.SizedBox(height: 12),
          summary,
        ],
      ),
    );

    return doc.save();
  }
}
