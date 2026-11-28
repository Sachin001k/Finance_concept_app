import 'package:flutter/material.dart';

/// A simple email check: something@something.something
String? validateEmail(String? v) {
  final email = v?.trim() ?? '';
  if (email.isEmpty) return 'Enter your email';
  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email) ? null : 'That doesn\'t look like an email';
}

/// The soft gradient page behind the log in / sign up forms.
class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key, required this.child, this.showBack = false});

  final Widget child;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: (showBack || Navigator.canPop(context)) ? AppBar(backgroundColor: Colors.transparent) : null,
      extendBodyBehindAppBar: true,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [scheme.primaryContainer, scheme.surface, scheme.surface],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app's logo with a gentle bounce when the screen opens.
class AuthLogo extends StatelessWidget {
  const AuthLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.6, end: 1),
          duration: const Duration(milliseconds: 700),
          curve: Curves.elasticOut,
          builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
          child: Container(
            width: size + 24,
            height: size + 24,
            decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(28)),
            child: Icon(Icons.auto_graph, size: size, color: scheme.onPrimary),
          ),
        ),
        const SizedBox(height: 12),
        Text('EconPlay', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
      ],
    );
  }
}

/// Shown when the build has no Supabase keys: accounts are off, guests only.
class OfflineNotice extends StatelessWidget {
  const OfflineNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.secondaryContainer,
      child: ListTile(
        leading: Icon(Icons.cloud_off, color: scheme.onSecondaryContainer),
        title: Text('Accounts are off in this build', style: TextStyle(color: scheme.onSecondaryContainer)),
        subtitle: Text(
          'Add Supabase keys to env.json to turn on log in. You can still play as a guest.',
          style: TextStyle(color: scheme.onSecondaryContainer),
        ),
      ),
    );
  }
}

/// A red box with an icon and the error message.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: scheme.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
          ),
        ],
      ),
    );
  }
}

/// "──── or ────"
class OrDivider extends StatelessWidget {
  const OrDivider({super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(child: Divider()),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text('or', style: Theme.of(context).textTheme.labelMedium),
      ),
      const Expanded(child: Divider()),
    ],
  );
}
