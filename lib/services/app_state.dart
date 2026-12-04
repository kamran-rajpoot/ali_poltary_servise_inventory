import 'package:flutter/foundation.dart';
import '../db/database.dart';
import '../models/app_user.dart';

/// Number shown in the red badge next to "Low Stock" in the sidebar.
final ValueNotifier<int> lowStockCount = ValueNotifier<int>(0);

/// Increase this number to rebuild the whole app (used after a Restore).
final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);

/// The user who is logged in (null = nobody is logged in).
final ValueNotifier<AppUser?> currentUser = ValueNotifier<AppUser?>(null);

Future<void> refreshLowStock() async {
  final rows = await AppDatabase.lowStockProducts();
  lowStockCount.value = rows.length;
}
