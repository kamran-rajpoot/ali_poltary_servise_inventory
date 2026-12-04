import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../db/database.dart';
import 'app_state.dart';

class BackupInfo {
  final String path;
  final String name;
  final DateTime modified;
  final int bytes;
  const BackupInfo(this.path, this.name, this.modified, this.bytes);

  /// Copy made automatically just before a restore.
  bool get isSafetyCopy => name.startsWith('before-restore-');
}

class BackupException implements Exception {
  final String message;
  const BackupException(this.message);
  @override
  String toString() => message;
}

class BackupService {
  static const _prefix = 'aps-backup-';
  static const _safetyPrefix = 'before-restore-';
  static const _supportedVersion = 3; // same number as in AppDatabase
  static const _tables = [
    'products',
    'customers',
    'purchases',
    'sales',
    'payments',
  ];

  static String _stamp() =>
      DateFormat('yyyy-MM-dd_HH-mm-ss').format(DateTime.now());

  static Future<BackupInfo> _info(File f) async {
    final st = await f.stat();
    return BackupInfo(f.path, p.basename(f.path), st.modified, st.size);
  }

  /// Backup files in [folder], newest first.
  static Future<List<BackupInfo>> list(String folder) async {
    final dir = Directory(folder);
    if (folder.isEmpty || !await dir.exists()) return [];
    final out = <BackupInfo>[];
    await for (final e in dir.list()) {
      if (e is! File) continue;
      final name = p.basename(e.path);
      if (!name.toLowerCase().endsWith('.db')) continue;
      if (!name.startsWith(_prefix) && !name.startsWith(_safetyPrefix))
        continue;
      out.add(await _info(e));
    }
    out.sort((a, b) => b.modified.compareTo(a.modified));
    return out;
  }

  /// Copies the whole database into [folder] as one file.
  static Future<BackupInfo> backupNow(
    String folder, {
    bool safetyCopy = false,
  }) async {
    final db = await AppDatabase.instance;
    // Move everything from the write-ahead log into aps.db first
    await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    final src = File(await AppDatabase.path);
    await Directory(folder).create(recursive: true);
    final dest = p.join(
      folder,
      '${safetyCopy ? _safetyPrefix : _prefix}${_stamp()}.db',
    );
    await src.copy(dest);
    return _info(File(dest));
  }

  /// Makes sure the file is a real, readable APS backup.
  static Future<void> _validate(String path) async {
    if (!await File(path).exists()) {
      throw const BackupException('The file was not found.');
    }
    Database? db;
    try {
      db = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      final t = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final names = {for (final r in t) r['name'] as String};
      for (final n in _tables) {
        if (!names.contains(n)) {
          throw BackupException(
            'This is not an APS backup file (table "$n" is missing).',
          );
        }
      }
      final v = await db.rawQuery('PRAGMA user_version');
      final version = (v.first.values.first as num).toInt();
      if (version > _supportedVersion) {
        throw const BackupException(
          'This backup was made by a newer version of the software.',
        );
      }
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException('This file is not a valid APS backup.');
    } finally {
      await db?.close();
    }
  }

  /// Replaces the current data with [backupPath].
  /// A safety copy of the current data is saved in [folder] first.
  static Future<void> restore(String backupPath, String folder) async {
    final live = await AppDatabase.path;
    if (p.equals(p.normalize(backupPath), p.normalize(live))) {
      throw const BackupException(
        'That file is the current database. Choose a backup file instead.',
      );
    }
    await _validate(backupPath);
    await backupNow(folder, safetyCopy: true);

    await AppDatabase.close();
    try {
      for (final ext in ['-wal', '-shm']) {
        final f = File('$live$ext');
        if (await f.exists()) await f.delete();
      }
      await File(backupPath).copy(live);
    } finally {
      await AppDatabase.instance; // open the database again
    }
    await refreshLowStock();
  }
}
