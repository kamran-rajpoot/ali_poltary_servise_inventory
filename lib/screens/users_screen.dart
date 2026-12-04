import 'package:flutter/material.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/app_user.dart';
import '../services/app_state.dart';
import '../services/user_service.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  List<AppUser> _users = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final u = await UserService.list();
    if (!mounted) return;
    setState(() {
      _users = u;
      _loading = false;
    });
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  bool _isSelf(AppUser u) => u.id == currentUser.value?.id;

  Future<void> _add() async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const UserFormDialog(),
    );
    if (ok == true) {
      _toast('User added');
      _load();
    }
  }

  Future<void> _edit(AppUser u) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UserFormDialog(user: u, isSelf: _isSelf(u)),
    );
    if (ok == true) {
      if (_isSelf(u)) currentUser.value = await UserService.get(u.id);
      _toast('User updated');
      _load();
    }
  }

  Future<void> _resetPassword(AppUser u) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ResetPasswordDialog(user: u),
    );
    if (ok == true) _toast('Password changed for ${u.username}');
  }

  Future<void> _delete(AppUser u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete user'),
        content: Text(
          'Delete "${u.username}"? Invoices already made by this user are not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await UserService.delete(u.id);
      _toast('User deleted');
      _load();
    } on UserException catch (e) {
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Cannot delete'),
          content: Text(e.message),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Users',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
              ),
              FilledButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.person_add_alt),
                label: const Text('Add New User'),
              ),
            ],
          ),
          const Text(
            'Admin can open every screen. Staff cannot open Monthly Reports, Users or Backup.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Card(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : LayoutBuilder(
                      builder: (context, c) => SingleChildScrollView(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minWidth: c.maxWidth),
                            child: DataTable(
                              columns: const [
                                DataColumn(label: Text('Username')),
                                DataColumn(label: Text('Full Name')),
                                DataColumn(label: Text('Role')),
                                DataColumn(label: Text('Status')),
                                DataColumn(label: Text('Created')),
                                DataColumn(label: Text('Actions')),
                              ],
                              rows: [
                                for (final u in _users)
                                  DataRow(
                                    cells: [
                                      DataCell(
                                        Text(
                                          _isSelf(u)
                                              ? '${u.username}  (you)'
                                              : u.username,
                                        ),
                                      ),
                                      DataCell(Text(u.fullName)),
                                      DataCell(Text(u.roleLabel)),
                                      DataCell(
                                        Text(
                                          u.active ? 'Active' : 'Disabled',
                                          style: TextStyle(
                                            color: u.active
                                                ? null
                                                : AppColors.dangerDark,
                                            fontWeight: u.active
                                                ? FontWeight.normal
                                                : FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          u.createdAt == null
                                              ? '-'
                                              : showDate(u.createdAt!),
                                        ),
                                      ),
                                      DataCell(
                                        Row(
                                          children: [
                                            OutlinedButton(
                                              onPressed: () => _edit(u),
                                              child: const Text('Edit'),
                                            ),
                                            const SizedBox(width: 8),
                                            OutlinedButton(
                                              onPressed: () =>
                                                  _resetPassword(u),
                                              child: const Text(
                                                'Reset Password',
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            OutlinedButton(
                                              onPressed: _isSelf(u)
                                                  ? null
                                                  : () => _delete(u),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: const Color(
                                                  0xFFA52222,
                                                ),
                                                side: const BorderSide(
                                                  color: AppColors.danger,
                                                ),
                                              ),
                                              child: const Text('Delete'),
                                            ),
                                          ],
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

/// Add / Edit user popup.
class UserFormDialog extends StatefulWidget {
  final AppUser? user;
  final bool isSelf;
  const UserFormDialog({super.key, this.user, this.isSelf = false});

  @override
  State<UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<UserFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _username;
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  late String _role;
  late bool _active;
  String? _error;
  bool _saving = false;

  bool get _isNew => widget.user == null;

  @override
  void initState() {
    super.initState();
    final u = widget.user;
    _name = TextEditingController(text: u?.fullName ?? '');
    _username = TextEditingController(text: u?.username ?? '');
    _role = u?.role ?? 'staff';
    _active = u?.active ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_isNew && _pass.text != _pass2.text) {
      setState(() => _error = 'The two passwords do not match.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_isNew) {
        await UserService.create(
          username: _username.text,
          fullName: _name.text,
          password: _pass.text,
          role: _role,
        );
      } else {
        await UserService.update(
          id: widget.user!.id,
          username: _username.text,
          fullName: _name.text,
          role: _role,
          active: _active,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on UserException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save. $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isNew ? 'Add New User' : 'Edit User'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Full Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _username,
                decoration: const InputDecoration(labelText: 'Username'),
              ),
              if (_isNew) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _pass,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password (at least 6 characters)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pass2,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm Password',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _role,
                decoration: const InputDecoration(labelText: 'Role'),
                items: const [
                  DropdownMenuItem(value: 'staff', child: Text('Staff')),
                  DropdownMenuItem(value: 'admin', child: Text('Admin')),
                ],
                onChanged: widget.isSelf
                    ? null
                    : (v) => setState(() => _role = v!),
              ),
              if (!_isNew)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Account is active'),
                  subtitle: const Text('A disabled user cannot log in.'),
                  value: _active,
                  onChanged: widget.isSelf
                      ? null
                      : (v) => setState(() => _active = v),
                ),
              if (widget.isSelf)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'You cannot change your own role or disable your own account.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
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
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Please wait...' : 'Save'),
        ),
      ],
    );
  }
}

class ResetPasswordDialog extends StatefulWidget {
  final AppUser user;
  const ResetPasswordDialog({super.key, required this.user});

  @override
  State<ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<ResetPasswordDialog> {
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_pass.text != _pass2.text) {
      setState(() => _error = 'The two passwords do not match.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await UserService.setPassword(widget.user.id, _pass.text);
      if (mounted) Navigator.pop(context, true);
    } on UserException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Reset password: ${widget.user.username}'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _pass,
              autofocus: true,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'New password (at least 6 characters)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pass2,
              obscureText: true,
              onSubmitted: (_) => _save(),
              decoration: const InputDecoration(
                labelText: 'Confirm new password',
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
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Change Password'),
        ),
      ],
    );
  }
}
