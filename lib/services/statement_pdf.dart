import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../core/format.dart';
import '../models/statement.dart';

class StatementPdf {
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
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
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

  static pw.Widget _sumLine(String label, String value, {bool bold = false}) {
    final style = pw.TextStyle(
      fontSize: bold ? 12 : 10,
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

  static Future<Uint8List> build(StatementData d, PdfPageFormat format) async {
    final doc = pw.Document(
      title: 'Statement - ${d.customer.name}',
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
                  'CUSTOMER STATEMENT',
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

    final c = d.customer;
    final customerBox = pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(width: 0.5, color: _line),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _infoLine('M/S', c.name),
          _infoLine('Ref', c.ref),
          _infoLine('Phone', c.phone),
          _infoLine('Address', c.address),
        ],
      ),
    );

    final rows = <pw.TableRow>[
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(color: PdfColors.black),
        children: [
          _cell('Date', bold: true, white: true),
          _cell('Description', bold: true, white: true),
          _cell('Invoice #', bold: true, white: true),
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
          _cell(qty(d.broughtForward), right: true, bold: true),
        ],
      ),
      for (final e in d.entries)
        pw.TableRow(
          children: [
            _cell(showDate(e.date)),
            _cell(e.description),
            _cell(e.invoiceNo.isEmpty ? '-' : e.invoiceNo),
            _cell(e.purchased == 0 ? '-' : qty(e.purchased), right: true),
            _cell(e.paid == 0 ? '-' : qty(e.paid), right: true),
            _cell(qty(e.balance), right: true),
          ],
        ),
      if (d.entries.isEmpty)
        pw.TableRow(
          children: [
            _cell(''),
            _cell('No transactions in this period.'),
            _cell(''),
            _cell(''),
            _cell(''),
            _cell(''),
          ],
        ),
    ];

    final table = pw.Table(
      border: pw.TableBorder.all(width: 0.5, color: _line),
      columnWidths: const {
        0: pw.FixedColumnWidth(58),
        1: pw.FlexColumnWidth(5),
        2: pw.FixedColumnWidth(46),
        3: pw.FlexColumnWidth(1.7),
        4: pw.FlexColumnWidth(1.7),
        5: pw.FlexColumnWidth(1.9),
      },
      children: rows,
    );

    final showCurrent = d.to.compareTo(today()) < 0;
    final summary = pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Container(
        width: 260,
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(width: 0.5, color: _line),
        ),
        child: pw.Column(
          children: [
            _sumLine('Balance brought forward', rs(d.broughtForward)),
            _sumLine('Total Purchased', rs(d.totalPurchased)),
            _sumLine('Total Paid', rs(d.totalPaid)),
            pw.Divider(thickness: 0.5, color: _line),
            _sumLine(
              'Closing Balance (${showDate(d.to)})',
              rs(d.closingBalance),
              bold: true,
            ),
            if (showCurrent) ...[
              pw.SizedBox(height: 4),
              _sumLine('Balance today', rs(d.currentBalance)),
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
          customerBox,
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
