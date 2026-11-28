import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../shared/application/rewards_controller.dart';
import 'auth_widgets.dart';

/// The first screen: log in, create an account, or play as a guest.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _logIn() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref.read(accountProvider.notifier).signIn(_email.text.trim(), _password.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (result.isOk) {
      context.go('/');
    } else {
      setState(() => _error = result.error);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    if (validateEmail(email) != null) {
      setState(() => _error = 'Type your email above first, then tap "Forgot password?".');
      return;
    }
    final error = await ref.read(authServiceProvider).sendPasswordReset(email);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error ?? 'Password reset link sent to $email')));
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(authServiceProvider).isConfigured;
    final text = Theme.of(context).textTheme;

    return AuthBackground(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthLogo(),
            const SizedBox(height: 24),
            Text('Welcome back!', style: text.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              'Log in to keep your coins and badges safe on every phone.',
              style: text.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (!online) ...[const OfflineNotice(), const SizedBox(height: 16)],
            TextFormField(
              controller: _email,
              enabled: online && !_busy,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
              validator: validateEmail,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              enabled: online && !_busy,
              obscureText: _hidePassword,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _logIn(),
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _hidePassword ? 'Show password' : 'Hide password',
                  icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _hidePassword = !_hidePassword),
                ),
              ),
              validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: online ? _forgotPassword : null, child: const Text('Forgot password?')),
            ),
            if (_error != null) ...[ErrorBanner(message: _error!), const SizedBox(height: 12)],
            FilledButton.icon(
              onPressed: online && !_busy ? _logIn : null,
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.login),
              label: const Text('Log in'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: online && !_busy ? () => context.push('/signup') : null,
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Create an account'),
            ),
            const SizedBox(height: 24),
            const OrDivider(),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: _busy ? null : () => context.push('/welcome'),
              icon: const Icon(Icons.sports_esports_outlined),
              label: const Text('Play as a guest'),
            ),
            Text(
              'Guests play offline; coins stay on this phone only.',
              style: text.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
