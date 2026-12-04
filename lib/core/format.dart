import 'package:intl/intl.dart';

final _num = NumberFormat('#,##0.##');

/// Money for screens and invoices: "Rs 12,345"
String rs(num v) => 'Rs ${_num.format(v)}';

/// Quantities and plain numbers: "1,200" or "2.5"
String qty(num v) => _num.format(v);

/// Dates are stored as yyyy-MM-dd and shown as dd-MM-yyyy.
String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String today() => isoDate(DateTime.now());

String showDate(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? iso : DateFormat('dd-MM-yyyy').format(d);
}

/// Round money to 2 decimals before saving.
double round2(double v) => (v * 100).roundToDouble() / 100;
