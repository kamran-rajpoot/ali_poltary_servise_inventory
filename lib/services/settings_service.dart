import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Small settings file: Documents\APS Inventory\settings.json
class SettingsService {
  static Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(dir.path, 'APS Inventory'));
    await folder.create(recursive: true);
    return File(p.join(folder.path, 'settings.json'));
  }

  static Future<Map<String, dynamic>> _read() async {
    try {
      final f = await _file();
      if (!await f.exists()) return {};
      final data = jsonDecode(await f.readAsString());
      return data is Map<String, dynamic> ? data : {};
    } catch (_) {
      return {};
    }
  }

  static Future<String> defaultBackupFolder() async {
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, 'APS Inventory', 'Backups');
  }

  static Future<String> backupFolder() async {
    final m = await _read();
    final v = m['backup_folder'];
    if (v is String && v.trim().isNotEmpty) return v;
    return defaultBackupFolder();
  }

  static Future<void> setBackupFolder(String path) async {
    final m = await _read();
    m['backup_folder'] = path;
    final f = await _file();
    await f.writeAsString(jsonEncode(m));
  }
}
