import 'package:campus_os/features/auth/auth_provider.dart';
import 'package:campus_os/features/auth/recovery_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _name = TextEditingController(),
      _email = TextEditingController(),
      _password = TextEditingController();
  bool _register = false, _busy = false;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_email.text.trim().isEmpty ||
        _password.text.isEmpty ||
        (_register &&
            (_name.text.trim().isEmpty || _password.text.length < 12))) {
      setState(
        () => _error =
            'Enter your details. New passwords must have at least 12 characters.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = ref.read(authProvider.notifier);
      if (_register) {
        await auth.register(
          _name.text.trim(),
          _email.text.trim(),
          _password.text,
        );
      } else {
        await auth.login(_email.text.trim(), _password.text);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        final rateLimited = error is DioException && error.response?.statusCode == 429;
        final retryAfter = error is DioException
            ? int.tryParse(error.response?.headers.value('retry-after') ?? '')
            : null;
        setState(
          () => _error = rateLimited
              ? 'Too many sign-in attempts. Try again in ${retryAfter ?? 60} seconds.'
              : 'Unable to sign in. Check your details and connection, then try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_register ? 'Create account' : 'Sign in')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            if (_register)
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
                enabled: !_busy,
              ),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Email'),
              enabled: !_busy,
            ),
            TextField(
              controller: _password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(labelText: 'Password'),
              enabled: !_busy,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(
                _busy
                    ? 'Please wait…'
                    : (_register ? 'Create account' : 'Sign in'),
              ),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _register = !_register;
                      _error = null;
                    }),
              child: Text(
                _register
                    ? 'Already have an account? Sign in'
                    : 'Create an account',
              ),
            ),
            if (!_register)
              TextButton(
                onPressed: _busy ? null : () async {
                  final reset = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => const RecoveryScreen()),
                  );
                  if (reset == true && mounted) {
                    _password.clear();
                    setState(() => _error = 'Password reset. Sign in with your new password.');
                  }
                },
                child: const Text('Forgot password?'),
              ),
          ],
        ),
      ),
    ),
  );
}
