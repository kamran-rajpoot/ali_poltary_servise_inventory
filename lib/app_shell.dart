import 'package:flutter/material.dart';
import 'core/theme.dart';
import 'db/database.dart';
import 'screens/backup_screen.dart';
import 'screens/customers_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/low_stock_screen.dart';
import 'screens/new_invoice_screen.dart';
import 'screens/products_screen.dart';
import 'screens/purchases_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/suppliers_screen.dart';
import 'screens/users_screen.dart';
import 'services/app_state.dart';
import 'widgets/app_logo.dart';
import 'widgets/low_stock_dialog.dart';

class _MenuItem {
  final String title;
  final IconData icon;
  final bool adminOnly;
  const _MenuItem(this.title, this.icon, {this.adminOnly = false});
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _all = [
    _MenuItem('Dashboard', Icons.dashboard_outlined),
    _MenuItem('Products', Icons.inventory_2_outlined),
    _MenuItem('Customers', Icons.people_outline),
    _MenuItem('New Invoice', Icons.receipt_long_outlined),
    _MenuItem('Purchases', Icons.local_shipping_outlined),
    _MenuItem('Suppliers', Icons.store_outlined, adminOnly: true),
    _MenuItem('Low Stock', Icons.warning_amber_outlined),
    _MenuItem('Monthly Reports', Icons.bar_chart_outlined, adminOnly: true),
    _MenuItem('Users', Icons.manage_accounts_outlined, adminOnly: true),
    _MenuItem('Backup', Icons.backup_outlined, adminOnly: true),
  ];

  int _index = 0; // the app opens on the Dashboard

  bool get _isAdmin => currentUser.value?.isAdmin ?? false;

  /// Menu items this user is allowed to open.
  List<_MenuItem> get _menu => [
    for (final m in _all)
      if (!m.adminOnly || _isAdmin) m,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startupAlert());
  }

  Future<void> _startupAlert() async {
    final rows = await AppDatabase.lowStockProducts();
    lowStockCount.value = rows.length;
    if (!mounted || rows.isEmpty) return;
    await showLowStockDialog(context, rows);
  }

  void _goTo(String title) {
    final i = _menu.indexWhere((m) => m.title == title);
    if (i >= 0) setState(() => _index = i);
  }

  Widget _page() {
    final menu = _menu;
    final i = _index < menu.length ? _index : 0;
    switch (menu[i].title) {
      case 'Dashboard':
        return DashboardScreen(onOpen: _goTo);
      case 'Products':
        return const ProductsScreen();
      case 'Customers':
        return const CustomersScreen();
      case 'New Invoice':
        return const NewInvoiceScreen();
      case 'Purchases':
        return const PurchasesScreen();
      case 'Suppliers':
        return const SuppliersScreen();
      case 'Low Stock':
        return const LowStockScreen();
      case 'Monthly Reports':
        return const ReportsScreen();
      case 'Users':
        return const UsersScreen();
      case 'Backup':
        return const BackupScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _logoHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Row(
        children: [
          // White rounded box so any logo colour is visible on the dark sidebar
          Container(
            width: 46,
            height: 46,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const AppLogo(size: 38),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'APS Inventory',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final menu = _menu;
    final user = currentUser.value;
    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 210,
            color: AppColors.navy,
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _logoHeader(),
                for (var i = 0; i < menu.length; i++) _item(menu, i),
                const Spacer(),
                if (user != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.displayName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          user.isAdmin ? 'Administrator' : 'Staff',
                          style: const TextStyle(
                            color: AppColors.sidebarText,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => currentUser.value = null,
                          icon: const Icon(Icons.logout, size: 16),
                          label: const Text('Log out'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white54),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Expanded(child: _page()),
        ],
      ),
    );
  }

  Widget _item(List<_MenuItem> menu, int i) {
    final selected = i == _index;
    final m = menu[i];
    return Material(
      color: selected ? AppColors.primary : Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _index = i),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              Icon(
                m.icon,
                size: 18,
                color: selected ? Colors.white : AppColors.sidebarText,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  m.title,
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.sidebarText,
                  ),
                ),
              ),
              if (m.title == 'Low Stock')
                ValueListenableBuilder<int>(
                  valueListenable: lowStockCount,
                  builder: (_, n, __) => n == 0
                      ? const SizedBox.shrink()
                      : Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          decoration: BoxDecoration(
                            color: AppColors.danger,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$n',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
