import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Saves bytes in Documents\APS Inventory\<subfolder>\<fileName> and returns the path.
Future<String> savePdfBytes(
  String subfolder,
  String fileName,
  Uint8List bytes,
) async {
  final dir = await getApplicationDocumentsDirectory();
  final folder = Directory(p.join(dir.path, 'APS Inventory', subfolder));
  await folder.create(recursive: true);
  final file = File(p.join(folder.path, fileName));
  await file.writeAsBytes(bytes);
  return file.path;
}

void showPdfSaved(BuildContext context, String path) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('PDF saved: $path'),
        duration: const Duration(seconds: 10),
        action: SnackBarAction(
          label: 'Show in folder',
          onPressed: () => Process.run('explorer.exe', ['/select,', path]),
        ),
      ),
    );
}
