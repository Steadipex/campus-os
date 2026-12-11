import 'package:campus_os/core/network/api_client.dart';
import 'package:campus_os/features/auth/auth_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _newPassword = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_current.text.isEmpty || _newPassword.text.length < 12) {
      setState(() => _error = 'Enter your current password and a new password of at least 12 characters.');
      return;
    }
    final account = ref.read(authProvider).value;
    if (account == null) return;
    setState(() { _busy = true; _error = null; });
    try {
      await ref.read(dioProvider).post<void>(
        '/api/auth/change-password',
        data: {'current_password': _current.text, 'new_password': _newPassword.text},
        options: Options(headers: {'Authorization': 'Bearer ${account.token}'}),
      );
      await ref.read(authProvider.notifier).clearExpiredSession();
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed. Sign in again.')));
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not change password. Check your current password and connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Change password')),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      const Text('Changing your password signs you out on all devices.'),
      TextField(controller: _current, obscureText: true, enabled: !_busy, decoration: const InputDecoration(labelText: 'Current password')),
      TextField(controller: _newPassword, obscureText: true, enabled: !_busy, decoration: const InputDecoration(labelText: 'New password')),
      if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      const SizedBox(height: 20),
      FilledButton(onPressed: _busy ? null : _submit, child: const Text('Change password')),
    ]),
  );
}
