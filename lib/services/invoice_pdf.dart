import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../core/format.dart';
import '../models/invoice_data.dart';

class InvoicePdf {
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
        _logoBytes = null; // no logo file: the black "APS" circle is used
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
          fontSize: 10,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: white ? PdfColors.white : PdfColors.black,
        ),
      ),
    );
  }

  static pw.Widget _field(String label, String value) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Text(
          '$label: ',
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 1),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(width: 0.5, color: _line),
              ),
            ),
            child: pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
          ),
        ),
      ],
    );
  }

  static pw.Widget _totalLine(String label, String value, {bool bold = false}) {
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

  static Future<Uint8List> build(InvoiceData d, PdfPageFormat format) async {
    final doc = pw.Document(
      title: 'Invoice ${d.invoiceNo}',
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
                  'SALE INVOICE',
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
              'Invoice #: ${d.invoiceNo}',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              'Date: ${showDate(d.date)}',
              style: const pw.TextStyle(fontSize: 10),
            ),
          ],
        ),
      ],
    );

    final fields = pw.Column(
      children: [
        _field('M/S', d.customerName),
        pw.SizedBox(height: 5),
        _field('Address', d.customerAddress),
        pw.SizedBox(height: 5),
        pw.Row(
          children: [
            pw.Expanded(child: _field('Sales Man', d.salesman)),
            pw.SizedBox(width: 12),
            pw.Expanded(child: _field('Remarks', d.remarks)),
          ],
        ),
      ],
    );

    // Item table. Blank rows are added so the invoice looks like the paper book.
    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.black),
        children: [
          _cell('SR #', bold: true, white: true),
          _cell('Product Name', bold: true, white: true),
          _cell('Packing', bold: true, white: true),
          _cell('Qty', bold: true, white: true, right: true),
          _cell('Rate', bold: true, white: true, right: true),
          _cell('Amount', bold: true, white: true, right: true),
        ],
      ),
      for (var i = 0; i < d.items.length; i++)
        pw.TableRow(
          children: [
            _cell('${i + 1}'),
            _cell(d.items[i].name),
            _cell(d.items[i].packing),
            _cell(qty(d.items[i].qty), right: true),
            _cell(qty(d.items[i].rate), right: true),
            _cell(qty(d.items[i].amount), right: true),
          ],
        ),
      for (var i = d.items.length; i < 12; i++)
        pw.TableRow(children: [for (var c = 0; c < 6; c++) _cell(' ')]),
    ];

    final table = pw.Table(
      border: pw.TableBorder.all(width: 0.5, color: _line),
      columnWidths: const {
        0: pw.FixedColumnWidth(34),
        1: pw.FlexColumnWidth(4),
        2: pw.FlexColumnWidth(1.6),
        3: pw.FlexColumnWidth(1.2),
        4: pw.FlexColumnWidth(1.4),
        5: pw.FlexColumnWidth(1.8),
      },
      children: rows,
    );

    final footer = pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Invoice Generated By: ____________________',
                style: const pw.TextStyle(fontSize: 10),
              ),
              pw.SizedBox(height: 14),
              pw.Text(
                'Received By: ____________________',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
        ),
        pw.Container(
          width: 230,
          child: pw.Column(
            children: [
              _totalLine('Invoice Totals', rs(d.total)),
              _totalLine('Previous Balance', rs(d.previousBalance)),
              _totalLine('Amount Paid', rs(d.paid)),
              pw.Divider(thickness: 0.5, color: _line),
              _totalLine('Total Balance', rs(d.totalBalance), bold: true),
            ],
          ),
        ),
      ],
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          header,
          pw.SizedBox(height: 12),
          fields,
          pw.SizedBox(height: 10),
          table,
          pw.SizedBox(height: 12),
          footer,
          pw.SizedBox(height: 16),
          pw.Text(
            'Chungi No. 5 Burewala',
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );

    return doc.save();
  }
}
