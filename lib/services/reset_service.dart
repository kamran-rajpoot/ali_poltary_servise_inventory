import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../db/database.dart';
import 'app_state.dart';

/// Developer tool: deletes ALL data and starts the app fresh.
class ResetService {
  /// A safety copy is saved first. Returns the path of that copy (or null).
  static Future<String?> eraseEverything() async {
    final live = await AppDatabase.path;
    String? safety;

    final liveFile = File(live);
    if (await liveFile.exists()) {
      final db = await AppDatabase.instance;
      await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
      final dir = await getApplicationDocumentsDirectory();
      final folder = p.join(dir.path, 'APS Inventory', 'Backups');
      await Directory(folder).create(recursive: true);
      final stamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(DateTime.now());
      safety = p.join(folder, 'before-wipe-$stamp.db');
      await liveFile.copy(safety);
    }

    await AppDatabase.close();
    for (final ext in ['', '-wal', '-shm']) {
      final f = File('$live$ext');
      if (await f.exists()) await f.delete();
    }
    final settings = File(p.join(p.dirname(live), 'settings.json'));
    if (await settings.exists()) await settings.delete();

    await AppDatabase.instance; // creates a fresh, empty database

    currentUser.value = null;
    lowStockCount.value = 0;
    dataVersion.value++; // rebuilds the app: the Create Admin screen opens
    return safety;
  }
}
