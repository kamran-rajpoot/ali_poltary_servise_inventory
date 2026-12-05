import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../models/app_user.dart';
import '../services/app_state.dart';
import '../services/reset_service.dart';
import '../services/user_service.dart';
import '../widgets/app_logo.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String? _error;
  late Future<List<AppUser>> _users;

  @override
  void initState() {
    super.initState();
    _users = UserService.list();
  }

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_busy) return;
    if (_user.text.trim().isEmpty || _pass.text.isEmpty) {
      setState(() => _error = 'Enter your username and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final u = await UserService.verify(_user.text, _pass.text);
    if (!mounted) return;
    if (u == null) {
      await Future.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Wrong username or password, or the account is disabled.';
      });
      return;
    }
    currentUser.value = u; // the app opens now
  }

  /// Developer only (debug mode): set a new password for the typed username.
  Future<void> _devReset() async {
    final users = await UserService.list();
    final name = _user.text.trim().toLowerCase();
    final match = users.where((u) => u.username.toLowerCase() == name).toList();
    if (!mounted) return;
    if (match.isEmpty) {
      setState(
        () => _error =
            'No user named "${_user.text.trim()}". Type one of the usernames shown below.',
      );
      return;
    }
    final ctl = TextEditingController();
    final newPass = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Reset password: ${match.first.username}'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'New password (at least 6 characters)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, ctl.text),
            child: const Text('Set Password'),
          ),
        ],
      ),
    );
    ctl.dispose();
    if (newPass == null || !mounted) return;
    try {
      await UserService.setPassword(match.first.id, newPass);
      if (!mounted) return;
      _pass.text = newPass;
      setState(() {
        _error = null;
        _users = UserService.list();
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Password changed. Click Login.')),
        );
    } on UserException catch (e) {
      setState(() => _error = e.message);
    }
  }

  /// Developer only (debug mode): erase ALL data and start fresh.
  Future<void> _devWipe() async {
    final ctl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => AlertDialog(
          title: const Text('Erase ALL data?'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This deletes every product, customer, invoice, payment, purchase and user, and starts the app fresh. '
                  'A safety copy of the current data is saved in the Backups folder first.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctl,
                  autofocus: true,
                  onChanged: (_) => setS(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Type DELETE to confirm',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: ctl.text.trim() == 'DELETE'
                  ? () => Navigator.pop(c, true)
                  : null,
              child: const Text('Erase Everything'),
            ),
          ],
        ),
      ),
    );
    ctl.dispose();
    if (ok != true || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ResetService.eraseEverything();
      // The app rebuilds by itself and opens the Create Admin screen.
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error =
              'Could not erase the data. Close any program that has aps.db open (for example the SQLite Viewer tab) and try again.\n$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SizedBox(
          width: 420,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: AppLogo(size: 84)),
                    const SizedBox(height: 14),
                    const Text(
                      'APS Inventory',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Text(
                      'Ali Poultry Service Burewala',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 22),
                    TextField(
                      controller: _user,
                      autofocus: true,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _pass,
                      obscureText: !_show,
                      onSubmitted: (_) => _login(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _show ? 'Hide password' : 'Show password',
                          onPressed: () => setState(() => _show = !_show),
                          icon: Icon(
                            _show ? Icons.visibility_off : Icons.visibility,
                          ),
                        ),
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: AppColors.dangerDark),
                        ),
                      ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: _busy ? null : _login,
                      child: Text(_busy ? 'Please wait...' : 'Login'),
                    ),
                    // Visible only while developing (debug mode)
                    if (kDebugMode) ...[
                      const Divider(height: 32),
                      // FutureBuilder<List<AppUser>>(
                      //   future: _users,
                      //   builder: (_, s) {
                      //     final list = s.data ?? const <AppUser>[];
                      //     return Text(
                      //       list.isEmpty
                      //           ? 'Developer: there are no users in this database.'
                      //           : 'Developer: users in this database: ${list.map((u) => '${u.username} (${u.roleLabel}${u.active ? '' : ', disabled'})').join(', ')}',
                      //       style: const TextStyle(
                      //         color: AppColors.muted,
                      //         fontSize: 12,
                      //       ),
                      //     );
                      //   },
                      // ),
                      // TextButton(
                      //   onPressed: _busy ? null : _devReset,
                      //   child: const Text(
                      //     // 'Developer: reset password for the username above',
                      //   ),
                      // ),
                      // TextButton(
                      //   onPressed: _busy ? null : _devWipe,
                      //   style: TextButton.styleFrom(
                      //     foregroundColor: AppColors.dangerDark,
                      //   ),
                      //   child: const Text(
                      //     'Developer: erase ALL data and start fresh',
                      //   ),
                      // ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
