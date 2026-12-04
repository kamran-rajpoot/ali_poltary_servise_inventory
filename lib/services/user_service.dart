import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../core/format.dart';
import '../db/database.dart';
import '../models/app_user.dart';

class UserException implements Exception {
  final String message;
  const UserException(this.message);
  @override
  String toString() => message;
}

class UserService {
  // ---------- passwords (salted SHA-256, repeated 20,000 times) ----------

  static String _newSalt() {
    final r = Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  static String _hash(String password, String salt) {
    final saltBytes = utf8.encode(salt);
    var d = sha256.convert([...saltBytes, ...utf8.encode(password)]).bytes;
    for (var i = 0; i < 20000; i++) {
      d = sha256.convert([...d, ...saltBytes]).bytes;
    }
    return base64Url.encode(d);
  }

  static String _pack(String password) {
    final salt = _newSalt();
    return '$salt:${_hash(password, salt)}';
  }

  static bool _check(String password, String stored) {
    final i = stored.indexOf(':');
    if (i < 0) return false;
    return _hash(password, stored.substring(0, i)) == stored.substring(i + 1);
  }

  // ---------- rules ----------

  static void _checkUsername(String u) {
    if (!RegExp(r'^[A-Za-z0-9._-]{3,}$').hasMatch(u)) {
      throw const UserException(
        'Username must be at least 3 characters (letters, numbers, dot, dash or underscore, no spaces).',
      );
    }
  }

  static void _checkPassword(String p) {
    if (p.length < 6) {
      throw const UserException('Password must be at least 6 characters.');
    }
  }

  static Future<bool> _usernameTaken(
    DatabaseExecutor db,
    String u,
    int? exceptId,
  ) async {
    final r = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM users WHERE username = ? AND id != ?',
      [u, exceptId ?? -1],
    );
    return (r.first['c'] as num) > 0;
  }

  static Future<int> _otherActiveAdmins(DatabaseExecutor db, int id) async {
    final r = await db.rawQuery(
      "SELECT COUNT(*) AS c FROM users WHERE role = 'admin' AND active = 1 AND id != ?",
      [id],
    );
    return (r.first['c'] as num).toInt();
  }

  // ---------- reading ----------

  static Future<int> count() async {
    final db = await AppDatabase.instance;
    final r = await db.rawQuery('SELECT COUNT(*) AS c FROM users');
    return (r.first['c'] as num).toInt();
  }

  static Future<List<AppUser>> list() async {
    final db = await AppDatabase.instance;
    final rows = await db.query(
      'users',
      orderBy:
          "CASE role WHEN 'admin' THEN 0 ELSE 1 END, username COLLATE NOCASE",
    );
    return rows.map(AppUser.fromMap).toList();
  }

  static Future<AppUser?> get(int id) async {
    final db = await AppDatabase.instance;
    final r = await db.query('users', where: 'id = ?', whereArgs: [id]);
    return r.isEmpty ? null : AppUser.fromMap(r.first);
  }

  /// Returns the user when the username and password are right and the user is active.
  static Future<AppUser?> verify(String username, String password) async {
    final db = await AppDatabase.instance;
    final r = await db.query(
      'users',
      where: 'username = ?',
      whereArgs: [username.trim()],
      limit: 1,
    );
    if (r.isEmpty) return null;
    final row = r.first;
    if (!_check(password, row['password_hash'] as String)) return null;
    final u = AppUser.fromMap(row);
    return u.active ? u : null;
  }

  // ---------- changing ----------

  static Future<AppUser> create({
    required String username,
    required String fullName,
    required String password,
    required String role,
  }) async {
    final db = await AppDatabase.instance;
    final u = username.trim();
    final n = fullName.trim();
    _checkUsername(u);
    _checkPassword(password);
    if (n.isEmpty) throw const UserException('Enter the full name.');
    if (role != 'admin' && role != 'staff') {
      throw const UserException('Choose a role.');
    }
    if (await _usernameTaken(db, u, null)) {
      throw const UserException('This username is already used.');
    }
    final id = await db.insert('users', {
      'username': u,
      'full_name': n,
      'password_hash': _pack(password),
      'role': role,
      'active': 1,
      'created_at': today(),
    });
    return (await get(id))!;
  }

  static Future<void> update({
    required int id,
    required String username,
    required String fullName,
    required String role,
    required bool active,
  }) async {
    final db = await AppDatabase.instance;
    final cur = await get(id);
    if (cur == null) throw const UserException('User not found.');
    final u = username.trim();
    final n = fullName.trim();
    _checkUsername(u);
    if (n.isEmpty) throw const UserException('Enter the full name.');
    if (await _usernameTaken(db, u, id)) {
      throw const UserException('This username is already used.');
    }
    if (cur.isAdmin && cur.active && (role != 'admin' || !active)) {
      if (await _otherActiveAdmins(db, id) == 0) {
        throw const UserException('There must be at least one active admin.');
      }
    }
    await db.update(
      'users',
      {'username': u, 'full_name': n, 'role': role, 'active': active ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> setPassword(int id, String password) async {
    _checkPassword(password);
    final db = await AppDatabase.instance;
    await db.update(
      'users',
      {'password_hash': _pack(password)},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> delete(int id) async {
    final db = await AppDatabase.instance;
    final cur = await get(id);
    if (cur == null) return;
    if (cur.isAdmin && cur.active && await _otherActiveAdmins(db, id) == 0) {
      throw const UserException('There must be at least one active admin.');
    }
    await db.delete('users', where: 'id = ?', whereArgs: [id]);
  }
}
