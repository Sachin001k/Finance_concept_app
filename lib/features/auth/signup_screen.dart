import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/application/rewards_controller.dart';
import 'auth_widgets.dart';

/// Create an account: nickname, email and password.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _nickname = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;

  @override
  void dispose() {
    _nickname.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  /// Back to Log in: pop if we came from there, so the player keeps the pages
  /// behind it (Settings, Home…) and isn't stranded on a lone Log in page.
  void _backToLogin() => context.canPop() ? context.pop() : context.go('/login');

  Future<void> _signUp() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(accountProvider.notifier)
        .signUp(_email.text.trim(), _password.text, _nickname.text.trim());
    if (!mounted) return;
    setState(() => _busy = false);

    if (result.isOk) {
      context.go('/');
    } else if (result.needsEmailConfirmation) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.mark_email_read_outlined),
          title: const Text('Check your email'),
          content: Text(
            'We sent a link to ${_email.text.trim()}. Tap it to confirm your account, then come back and log in.',
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
        ),
      );
      if (mounted) _backToLogin();
    } else {
      setState(() => _error = result.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AuthBackground(
      showBack: true,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthLogo(size: 56),
            const SizedBox(height: 16),
            Text('Create your account', style: text.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              'Keep your coins and badges safe, and climb the leaderboard.',
              style: text.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _nickname,
              enabled: !_busy,
              maxLength: 20,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Nickname',
                helperText: 'Shown on the leaderboard. Don\'t use your full name.',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Pick a nickname' : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _email,
              enabled: !_busy,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined)),
              validator: validateEmail,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              enabled: !_busy,
              obscureText: _hidePassword,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Password',
                helperText: 'At least 6 characters.',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _hidePassword ? 'Show password' : 'Hide password',
                  icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _hidePassword = !_hidePassword),
                ),
              ),
              validator: (v) => (v == null || v.length < 6) ? 'Use at least 6 characters' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirm,
              enabled: !_busy,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _signUp(),
              decoration: const InputDecoration(labelText: 'Confirm password', prefixIcon: Icon(Icons.lock_reset)),
              validator: (v) => v != _password.text ? 'Passwords don\'t match' : null,
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[ErrorBanner(message: _error!), const SizedBox(height: 12)],
            FilledButton.icon(
              onPressed: _busy ? null : _signUp,
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.rocket_launch_outlined),
              label: const Text('Sign up'),
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: _busy ? null : _backToLogin, child: const Text('Already have an account? Log in')),
          ],
        ),
      ),
    );
  }
}
