import 'dart:convert';
import 'dart:io';

/// Windows file and folder pickers (no extra package needed).
class FileDialogs {
  static const _utf8 =
      r"[Console]::OutputEncoding = [System.Text.Encoding]::UTF8; ";

  static Future<String?> _run(String script) async {
    try {
      final r = await Process.run('powershell.exe', [
        '-NoProfile',
        '-STA',
        '-Command',
        '$_utf8$script',
      ], stdoutEncoding: utf8);
      final out = (r.stdout as String).trim();
      return out.isEmpty ? null : out;
    } catch (_) {
      return null;
    }
  }

  static String _q(String? s) => (s ?? '').replaceAll("'", "''");

  static Future<String?> pickFolder({String? initial}) {
    final script = [
      'Add-Type -AssemblyName System.Windows.Forms',
      r'$d = New-Object System.Windows.Forms.FolderBrowserDialog',
      r"$d.Description = 'Choose the backup folder'",
      "\$s = '${_q(initial)}'",
      r'if ($s -ne "" -and (Test-Path $s)) { $d.SelectedPath = $s }',
      r'if ($d.ShowDialog() -eq "OK") { Write-Output $d.SelectedPath }',
    ].join('; ');
    return _run(script);
  }

  static Future<String?> pickBackupFile({String? initialFolder}) {
    final script = [
      'Add-Type -AssemblyName System.Windows.Forms',
      r'$d = New-Object System.Windows.Forms.OpenFileDialog',
      r"$d.Title = 'Choose a backup file'",
      r"$d.Filter = 'APS backup (*.db)|*.db|All files (*.*)|*.*'",
      "\$s = '${_q(initialFolder)}'",
      r'if ($s -ne "" -and (Test-Path $s)) { $d.InitialDirectory = $s }',
      r'if ($d.ShowDialog() -eq "OK") { Write-Output $d.FileName }',
    ].join('; ');
    return _run(script);
  }
}
