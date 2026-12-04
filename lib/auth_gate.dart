import 'package:flutter/material.dart';
import 'app_shell.dart';
import 'models/app_user.dart';
import 'screens/login_screen.dart';
import 'screens/setup_admin_screen.dart';
import 'services/app_state.dart';
import 'services/user_service.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _loading = true;
  bool _hasUsers = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final n = await UserService.count();
    // After a Restore the logged-in user may not exist any more
    final cu = currentUser.value;
    if (cu != null) {
      final fresh = await UserService.get(cu.id);
      currentUser.value = (fresh != null && fresh.active) ? fresh : null;
    }
    if (!mounted) return;
    setState(() {
      _hasUsers = n > 0;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_hasUsers) {
      return SetupAdminScreen(
        onDone: (u) {
          currentUser.value = u;
          setState(() => _hasUsers = true);
        },
      );
    }
    return ValueListenableBuilder<AppUser?>(
      valueListenable: currentUser,
      builder: (_, u, __) =>
          u == null ? const LoginScreen() : AppShell(key: ValueKey(u.id)),
    );
  }
}
