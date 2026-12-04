import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme.dart';
import '../db/database.dart';
import '../services/app_state.dart';
import '../services/backup_service.dart';
import '../services/file_dialogs.dart';
import '../services/settings_service.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final _folder = TextEditingController();
  List<BackupInfo> _items = [];
  int _dbBytes = 0;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _folder.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    _folder.text = await SettingsService.backupFolder();
    await _refresh();
  }

  Future<void> _refresh() async {
    final items = await BackupService.list(_folder.text.trim());
    final f = File(await AppDatabase.path);
    final size = await f.exists() ? await f.length() : 0;
    if (!mounted) return;
    setState(() {
      _items = items;
      _dbBytes = size;
      _loading = false;
    });
  }

  // Newest real backup (copies made before a restore do not count)
  BackupInfo? get _last {
    for (final b in _items) {
      if (!b.isSafetyCopy) return b;
    }
    return null;
  }

  static String _size(int bytes) => bytes >= 1048576
      ? '${(bytes / 1048576).toStringAsFixed(2)} MB'
      : '${(bytes / 1024).toStringAsFixed(0)} KB';

  static String _when(DateTime d) =>
      DateFormat('dd-MM-yyyy  hh:mm a').format(d);

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _alert(String title, String message) {
    return showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickFolder() async {
    final path = await FileDialogs.pickFolder(initial: _folder.text.trim());
    if (path == null) return;
    _folder.text = path;
    await SettingsService.setBackupFolder(path);
    await _refresh();
  }

  Future<void> _openFolder() async {
    final folder = _folder.text.trim();
    if (folder.isEmpty) return;
    await Directory(folder).create(recursive: true);
    await Process.run('explorer.exe', [folder]);
  }

  Future<void> _backupNow() async {
    final folder = _folder.text.trim();
    if (folder.isEmpty) {
      await _alert('Backup folder', 'Choose a backup folder first.');
      return;
    }
    setState(() => _busy = true);
    try {
      await SettingsService.setBackupFolder(folder);
      final b = await BackupService.backupNow(folder);
      await _refresh();
      if (mounted) _toast('Backup saved: ${b.name}');
    } catch (e) {
      if (mounted) {
        await _alert(
          'Backup failed',
          'The backup could not be saved. Check that the folder exists, the drive is connected and the folder is not write-protected.\n\n$e',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreFromFile() async {
    final path = await FileDialogs.pickBackupFile(
      initialFolder: _folder.text.trim(),
    );
    if (path == null) return;
    await _restore(path, path.split(RegExp(r'[\\/]')).last);
  }

  Future<void> _restore(String path, String label) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Restore backup?'),
        content: Text(
          'All current data (products, customers, invoices, payments, purchases) will be replaced by the data in:\n\n$label\n\n'
          'A safety copy of the current data is saved first. Close other programs that have the database open (for example the SQLite Viewer tab).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await BackupService.restore(path, _folder.text.trim());
    } on BackupException catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        await _alert('Restore failed', e.message);
      }
      return;
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        await _alert(
          'Restore failed',
          'The data could not be restored. Your previous data is still safe.\n\n$e',
        );
      }
      return;
    }
    if (!mounted) return;
    await _alert(
      'Restore complete',
      'The backup was restored. The app will now reload with the restored data.',
    );
    dataVersion.value++; // rebuilds the whole app
  }

  @override
  Widget build(BuildContext context) {
    final last = _last;
    final days = last == null
        ? null
        : DateTime.now().difference(last.modified).inDays;
    final stale = last == null || days! > 7;
    final count = _items.where((b) => !b.isSafetyCopy).length;

    Widget stat(String label, String value, {Color? color}) => Expanded(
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
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Backup',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!_loading && stale)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                      last == null
                          ? 'No backup found in this folder yet. Click Backup Now.'
                          : 'The last backup is $days day(s) old. Take a new backup.',
                      style: const TextStyle(color: Color(0xFF9B1C1C)),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              stat(
                'Last Backup',
                last == null ? 'Never' : _when(last.modified),
                color: stale ? AppColors.dangerDark : null,
              ),
              const SizedBox(width: 12),
              stat('Backups Saved', '$count'),
              const SizedBox(width: 12),
              stat('Database Size', _size(_dbBytes)),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _folder,
                          decoration: const InputDecoration(
                            labelText: 'Backup folder',
                          ),
                          onSubmitted: (_) async {
                            await SettingsService.setBackupFolder(
                              _folder.text.trim(),
                            );
                            _refresh();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _pickFolder,
                        child: const Text('Browse'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _openFolder,
                        child: const Text('Open Folder'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: _busy ? null : _backupNow,
                        icon: const Icon(Icons.backup_outlined, size: 18),
                        label: Text(_busy ? 'Please wait...' : 'Backup Now'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _restoreFromFile,
                        icon: const Icon(Icons.restore, size: 18),
                        label: const Text('Restore from File'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Tip: choose a folder on a pen drive or another drive. Backups kept only on this computer are lost if its disk fails.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Card(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _items.isEmpty
                  ? const Center(child: Text('No backups in this folder yet.'))
                  : LayoutBuilder(
                      builder: (context, c) => SingleChildScrollView(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minWidth: c.maxWidth),
                            child: DataTable(
                              columns: const [
                                DataColumn(label: Text('Date')),
                                DataColumn(label: Text('File')),
                                DataColumn(label: Text('Size'), numeric: true),
                                DataColumn(label: Text('Action')),
                              ],
                              rows: [
                                for (final b in _items)
                                  DataRow(
                                    cells: [
                                      DataCell(Text(_when(b.modified))),
                                      DataCell(
                                        Text(
                                          b.isSafetyCopy
                                              ? '${b.name}  (safety copy)'
                                              : b.name,
                                        ),
                                      ),
                                      DataCell(Text(_size(b.bytes))),
                                      DataCell(
                                        OutlinedButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _restore(b.path, b.name),
                                          child: const Text('Restore'),
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
