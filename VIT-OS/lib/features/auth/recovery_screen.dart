import 'package:campus_os/core/network/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RecoveryScreen extends ConsumerStatefulWidget {
  const RecoveryScreen({super.key});

  @override
  ConsumerState<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends ConsumerState<RecoveryScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _confirming = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final confirming = _confirming;
    if (confirming && (_code.text.trim().length != 43 || _password.text.length < 12)) {
      setState(() => _message = 'Enter the emailed code and at least 12 password characters.');
      return;
    }
    if (!confirming && _email.text.trim().isEmpty) {
      setState(() => _message = 'Enter your account email.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await ref.read(dioProvider).post<void>(
        confirming ? '/api/auth/recovery/confirm' : '/api/auth/recovery/request',
        data: confirming
            ? {'code': _code.text.trim(), 'new_password': _password.text}
            : {'email': _email.text.trim()},
      );
      if (!mounted) return;
      if (confirming) {
        Navigator.pop(context, true);
        return;
      }
      setState(() {
        _confirming = true;
        _message = 'If an account exists, check your email for a code.';
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() => _message = switch (error.response?.statusCode) {
        400 => 'The code is invalid or expired. Request another code.',
        422 => 'Check the details you entered.',
        429 => 'Too many attempts. Wait a minute and try again.',
        503 => 'Email recovery is currently unavailable.',
        _ => 'Could not reach CampusOS. Try again.',
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reset password')),
    body: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
        if (_confirming) ...[
          TextField(controller: _code, enabled: !_busy, autocorrect: false,
            enableSuggestions: false, decoration: const InputDecoration(labelText: 'Recovery code')),
          TextField(controller: _password, enabled: !_busy, obscureText: true,
            decoration: const InputDecoration(labelText: 'New password')),
        ] else
          TextField(controller: _email, enabled: !_busy, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email')),
        if (_message != null) Padding(
          padding: const EdgeInsets.only(top: 16), child: Text(_message!),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy ? null : _submit,
          child: Text(_confirming ? 'Reset password' : 'Send recovery code')),
        TextButton(onPressed: _busy ? null : () => setState(() {
          _confirming = !_confirming;
          _message = null;
        }), child: Text(_confirming ? 'Request another code' : 'I have a code')),
      ]),
    )),
  );
}
