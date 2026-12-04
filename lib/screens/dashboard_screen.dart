import 'package:flutter/material.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../services/dashboard_service.dart';
import 'invoice_preview_page.dart';

class DashboardScreen extends StatefulWidget {
  /// Switches the sidebar to another screen (for example 'Low Stock').
  final void Function(String title) onOpen;
  const DashboardScreen({super.key, required this.onOpen});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DashboardData? _d;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await DashboardService.load();
    if (mounted) setState(() => _d = d);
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
              Text(
                value,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lowCard(DashboardData d) {
    final items = d.lowItems.take(8).toList();
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Low Stock',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (d.lowItems.isNotEmpty)
                    TextButton(
                      onPressed: () => widget.onOpen('Low Stock'),
                      child: Text('View all (${d.lowItems.length})'),
                    ),
                ],
              ),
              const Divider(),
              Expanded(
                child: items.isEmpty
                    ? const Center(
                        child: Text('All products have enough stock.'),
                      )
                    : ListView(
                        children: [
                          for (final r in items)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text('${r['name']}'),
                              subtitle: Text('${r['packing'] ?? ''}'),
                              trailing: Text(
                                '${qty(r['stock_qty'] as num)} / limit ${qty(r['low_stock_limit'] as num)}',
                                style: const TextStyle(
                                  color: AppColors.dangerDark,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _recentCard(DashboardData d) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Recent Invoices',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Divider(),
              Expanded(
                child: d.recentInvoices.isEmpty
                    ? const Center(child: Text('No invoices yet.'))
                    : ListView(
                        children: [
                          for (final r in d.recentInvoices)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Invoice ${r['invoice_no']}  -  ${r['customer_name']}',
                              ),
                              subtitle: Text(showDate('${r['date']}')),
                              trailing: Text(
                                rs(r['total'] as num),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onTap: () => openInvoicePreview(
                                context,
                                '${r['invoice_no']}',
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) return const Center(child: CircularProgressIndicator());
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Dashboard',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                showDate(today()),
                style: const TextStyle(color: AppColors.muted),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (d.lowItems.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0F0),
                border: Border.all(color: const Color(0xFFF1B5B5)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: Color(0xFF9B1C1C),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${d.lowItems.length} item(s) are low on stock.',
                      style: const TextStyle(color: Color(0xFF9B1C1C)),
                    ),
                  ),
                  TextButton(
                    onPressed: () => widget.onOpen('Low Stock'),
                    child: const Text('Open Low Stock'),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              _stat("Today's Sales", rs(d.todaySales)),
              const SizedBox(width: 12),
              _stat('Invoices Today', '${d.invoicesToday}'),
              const SizedBox(width: 12),
              _stat(
                'Low Stock Items',
                '${d.lowItems.length}',
                color: d.lowItems.isEmpty ? null : AppColors.dangerDark,
              ),
              const SizedBox(width: 12),
              _stat(
                'Total Customer Balance',
                rs(d.totalBalance),
                color: d.totalBalance > 0 ? AppColors.dangerDark : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _lowCard(d),
                const SizedBox(width: 12),
                _recentCard(d),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
