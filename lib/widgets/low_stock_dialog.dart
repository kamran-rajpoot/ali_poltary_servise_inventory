import 'package:flutter/material.dart';
import '../core/format.dart';
import '../core/theme.dart';

Future<void> showLowStockDialog(
  BuildContext context,
  List<Map<String, Object?>> rows, {
  String? title,
}) {
  return showDialog(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title ?? '${rows.length} item(s) low on stock'),
      content: SizedBox(
        width: 460,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final r in rows.take(30))
              ListTile(
                dense: true,
                title: Text('${r['name']}'),
                subtitle: Text('${r['packing'] ?? ''}'),
                trailing: Text(
                  '${qty(r['stock_qty'] as num)} left (limit ${qty(r['low_stock_limit'] as num)})',
                  style: const TextStyle(
                    color: AppColors.dangerDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (rows.length > 30)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  '...and ${rows.length - 30} more. See the Low Stock screen.',
                ),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
