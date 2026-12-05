import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/geo/phone_country_button.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/features/admin/user_models.dart';
import 'package:garbigo_frontend/features/wallet/widgets/phone_owner_check.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

/// A plain yes or no question. Returns true when the person confirms.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
}) async {
  final p = context.palette;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: danger ? FilledButton.styleFrom(backgroundColor: p.danger, foregroundColor: Colors.white) : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

String generatePassword([int length = 14]) {
  const letters = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ';
  const digits = '23456789';
  const symbols = '!#\$%&*?';
  final random = Random.secure();
  const pool = letters + digits + symbols;
  final chars = <String>[
    letters[random.nextInt(letters.length)],
    letters[random.nextInt(letters.length)].toUpperCase(),
    digits[random.nextInt(digits.length)],
    symbols[random.nextInt(symbols.length)],
    for (var i = 4; i < length; i++) pool[random.nextInt(pool.length)],
  ]..shuffle(random);
  return chars.join();
}

/// Creates an account. Returns true when one was created.
Future<bool> showCreateAccount(BuildContext context) async {
  final done = await showDialog<bool>(
    context: context,
    builder: (_) => const _CreateAccountDialog(),
  );
  return done ?? false;
}

class _CreateAccountDialog extends ConsumerStatefulWidget {
  const _CreateAccountDialog();

  @override
  ConsumerState<_CreateAccountDialog> createState() => _CreateAccountDialogState();
}

class _CreateAccountDialogState extends ConsumerState<_CreateAccountDialog> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  String _role = 'CLIENT';
  bool _verified = true;
  bool _show = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _phone, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    if (_first.text.trim().isEmpty || email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Enter a first name and a valid email address.');
      return;
    }
    if (_password.text.length < 8) {
      setState(() => _error = 'The password needs at least 8 characters.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sendRequest(ref.read(rootDioProvider), 'POST', '/users', body: {
        'firstName': _first.text.trim(),
        'lastName': _last.text.trim(),
        'email': email,
        'phoneNumber': _phone.text.trim(),
        'password': _password.text,
        'role': _role,
        'verified': _verified,
        'active': true,
      });
      if (!mounted) return;
      Helpers.showToast('Account created');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = failureMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: const Text('New account'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: TextField(controller: _first, decoration: const InputDecoration(labelText: 'First name'))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: _last, decoration: const InputDecoration(labelText: 'Last name'))),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Phone (optional)',
                  helperText: 'Pick the country code, then type the number',
                  prefixIcon: PhoneCountryButton(controller: _phone),
                ),
              ),
              SafaricomNameCheck(controller: _phone),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _role,
                decoration: const InputDecoration(labelText: 'Role'),
                items: [
                  for (final role in accountRoles) DropdownMenuItem(value: role, child: Text(roleLabel(role))),
                ],
                onChanged: (value) => setState(() => _role = value ?? 'CLIENT'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: !_show,
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: 'Share it with the person safely. They can change it after signing in.',
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: _show ? 'Hide' : 'Show',
                        onPressed: () => setState(() => _show = !_show),
                        icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                      ),
                      IconButton(
                        tooltip: 'Generate a strong password',
                        onPressed: () => setState(() {
                          _password.text = generatePassword();
                          _show = true;
                        }),
                        icon: const Icon(Icons.auto_fix_high_outlined),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _verified,
                onChanged: (value) => setState(() => _verified = value),
                title: const Text('Mark as verified'),
                subtitle: const Text('People can only sign in once their account is verified.'),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: InfoBanner(message: _error!, icon: Icons.error_outline, tone: p.danger),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Create account'),
        ),
      ],
    );
  }
}

/// Edits a person's details. Returns true when something was saved.
Future<bool> showEditAccount(BuildContext context, Account account) async {
  final done = await showDialog<bool>(
    context: context,
    builder: (_) => _EditAccountDialog(account: account),
  );
  return done ?? false;
}

class _EditAccountDialog extends ConsumerStatefulWidget {
  const _EditAccountDialog({required this.account});

  final Account account;

  @override
  ConsumerState<_EditAccountDialog> createState() => _EditAccountDialogState();
}

class _EditAccountDialogState extends ConsumerState<_EditAccountDialog> {
  late final _first = TextEditingController(text: widget.account.firstName);
  late final _middle = TextEditingController(text: widget.account.middleName);
  late final _last = TextEditingController(text: widget.account.lastName);
  late final _username = TextEditingController(text: widget.account.username);
  late final _email = TextEditingController(text: widget.account.email);
  late final _phone = TextEditingController(text: widget.account.phone);
  late final _address = TextEditingController(text: widget.account.address);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_first, _middle, _last, _username, _email, _phone, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final a = widget.account;
    final body = <String, dynamic>{};
    void changed(String key, String now, String before) {
      if (now.trim() != before) body[key] = now.trim();
    }

    changed('firstName', _first.text, a.firstName);
    changed('middleName', _middle.text, a.middleName);
    changed('lastName', _last.text, a.lastName);
    changed('username', _username.text, a.username);
    changed('email', _email.text, a.email);
    changed('phoneNumber', _phone.text, a.phone);
    changed('homeAddress', _address.text, a.address);
    if (body.isEmpty) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sendRequest(ref.read(rootDioProvider), 'PUT', '/users/${a.id}', body: body);
      if (!mounted) return;
      Helpers.showToast('Details saved');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = failureMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: Text('Edit ${widget.account.name}'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: TextField(controller: _first, decoration: const InputDecoration(labelText: 'First name'))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: _middle, decoration: const InputDecoration(labelText: 'Middle name'))),
                ],
              ),
              const SizedBox(height: 12),
              TextField(controller: _last, decoration: const InputDecoration(labelText: 'Last name')),
              const SizedBox(height: 12),
              TextField(controller: _username, decoration: const InputDecoration(labelText: 'Username')),
              const SizedBox(height: 12),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  helperText: 'Changing the email marks the account as not verified.',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Phone',
                  prefixIcon: PhoneCountryButton(controller: _phone),
                ),
              ),
              SafaricomNameCheck(controller: _phone),
              const SizedBox(height: 12),
              TextField(controller: _address, decoration: const InputDecoration(labelText: 'Home address')),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: InfoBanner(message: _error!, icon: Icons.error_outline, tone: p.danger),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Save'),
        ),
      ],
    );
  }
}

/// Changes a person's role. Returns true when it changed.
Future<bool> showChangeRole(BuildContext context, WidgetRef ref, Account account) async {
  final p = context.palette;
  var chosen = account.role;
  final picked = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text('Role for ${account.name}'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final role in accountRoles)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => setState(() => chosen = role),
                  leading: Icon(
                    role == chosen ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    color: role == chosen ? p.primary : p.textMuted,
                  ),
                  title: Text(roleLabel(role)),
                  subtitle: Text(_roleNote(role)),
                ),
              if (chosen == 'ADMIN' && account.role != 'ADMIN')
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: InfoBanner(
                    message: 'Administrators can see and change everything. Be sure about this one.',
                    icon: Icons.warning_amber_outlined,
                    tone: p.warning,
                  ),
                ),
              if (account.role == 'ADMIN' && chosen != 'ADMIN')
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: InfoBanner(
                    message: 'They lose administrator access and are signed out everywhere.',
                    icon: Icons.info_outline,
                    tone: p.warning,
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: chosen == account.role ? null : () => Navigator.of(ctx).pop(chosen),
            child: const Text('Change role'),
          ),
        ],
      ),
    ),
  );
  if (picked == null) return false;
  try {
    await sendRequest(ref.read(rootDioProvider), 'PUT', '/users/${account.id}', body: {'role': picked});
    Helpers.showToast('Role changed to ${roleLabel(picked)}');
    return true;
  } catch (e) {
    Helpers.showToast(failureMessage(e), isError: true);
    return false;
  }
}

String _roleNote(String role) {
  switch (role) {
    case 'ADMIN':
      return 'Full access, including users and security';
    case 'OPERATIONS':
      return 'Runs pickups, septic services and collectors';
    case 'FINANCE':
      return 'Finance, payouts and reconciliation';
    case 'SUPPORT':
      return 'Complaints and customer questions';
    case 'COLLECTOR':
      return 'Carries out pickups and septic jobs';
    default:
      return 'Requests pickups and septic services';
  }
}

/// Shows what a bulk action did to each account.
Future<void> showBulkResult(BuildContext context, Map<String, dynamic> result, Map<String, Account> byId) {
  final p = context.palette;
  final outcomes = (result['outcomes'] as List? ?? const []).whereType<Map>().toList();
  final failed = outcomes.where((o) => o['ok'] != true).toList();
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('${result['succeeded'] ?? 0} done, ${result['failed'] ?? 0} skipped'),
      content: SizedBox(
        width: 460,
        child: failed.isEmpty
            ? const Text('Every selected account was updated.')
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('These accounts were left as they were:', style: TextStyle(color: p.textMuted)),
                    const SizedBox(height: 8),
                    for (final o in failed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          '${byId[o['id']]?.name ?? o['id']}: ${o['message']}',
                          style: TextStyle(color: p.textStrong, height: 1.35),
                        ),
                      ),
                  ],
                ),
              ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close'))],
    ),
  );
}
