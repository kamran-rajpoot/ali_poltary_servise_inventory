import 'package:flutter/material.dart';
import 'auth_gate.dart';
import 'core/theme.dart';
import 'db/database.dart';
import 'services/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppDatabase.instance; // creates or upgrades the database
  runApp(const ApsApp());
}

class ApsApp extends StatelessWidget {
  const ApsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'APS Inventory',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // A new key rebuilds the whole app (used after a Restore)
      home: ValueListenableBuilder<int>(
        valueListenable: dataVersion,
        builder: (_, v, __) => AuthGate(key: ValueKey(v)),
      ),
    );
  }
}
