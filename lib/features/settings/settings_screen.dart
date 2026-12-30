import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/engine/game_config.dart';
import '../../shared/application/review_controller.dart';
import '../../shared/application/rewards_controller.dart';

/// Name, difficulty, reset data and about.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _editName(BuildContext context, WidgetRef ref) async {
    final settings = ref.read(settingsProvider);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NicknameDialog(initial: settings.playerName),
    );
    if (name != null && name.isNotEmpty) {
      await ref.read(settingsProvider.notifier).update(settings.copyWith(playerName: name));
    }
  }

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final signedIn = ref.read(accountProvider) != null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber),
        title: const Text('Delete all game history?'),
        content: Text(
          signedIn
              // Only the phone's game history is deleted; coins and badges are reset
              // here and online. Games already uploaded stay until the account is deleted.
              ? 'Every saved game and score on this phone will be deleted, and your coins and badges '
                    'will be reset (here and in your online backup). Games already backed up online stay '
                    'in your account; to remove them, use Delete account. This cannot be undone.'
              : 'Every saved game, score, coin and badge on this phone will be deleted. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(sessionRepositoryProvider).clearAll();
    await ref.read(walletProvider.notifier).reset();
    await ref.read(savedReviewsProvider.notifier).clear();
    ref.invalidate(progressProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Game history deleted')));
    }
  }

  /// Google Play requires apps with accounts to let players delete them.
  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_forever_outlined),
        title: const Text('Delete your account?'),
        content: const Text(
          'Your account, coins, badges and game history will be deleted from the cloud and from this phone. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final error = await ref.read(accountProvider.notifier).deleteAccount();
    if (!context.mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your account was deleted.')));
    context.go('/login');
  }

  /// Google Play requires a privacy policy link inside the app. We show a short
  /// summary and the full policy's web address, with a button to copy it
  /// (opening a browser would need an extra package).
  Future<void> _showPrivacyPolicy(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.privacy_tip_outlined),
        title: const Text('Privacy policy'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '• Guests: nothing leaves this phone.\n'
                '• With an account: we store your email, nickname, coins, badges and game scores '
                '(with Supabase) to back them up and show the leaderboard.\n'
                '• No ads, no tracking, and we never sell your data.\n'
                '• Delete your account any time in Settings → Delete account.\n\n'
                'Read the full policy at:',
              ),
              SizedBox(height: 8),
              // Selectable so the player can long-press and copy it too.
              SelectableText(kPrivacyPolicyUrl, style: TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(const ClipboardData(text: kPrivacyPolicyUrl));
              if (!context.mounted) return;
              Navigator.pop(context);
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Link copied. Paste it into your browser.')));
            },
            child: const Text('Copy link'),
          ),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> _logOut(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('Your coins and badges are saved in your account. Log in again to get them back.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Log out')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(accountProvider.notifier).signOut();
    if (context.mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final user = ref.watch(accountProvider);
    final online = ref.watch(authServiceProvider).isConfigured;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        children: [
          // Account: who is signed in, or an invitation for guests to sign up.
          if (user != null) ...[
            ListTile(
              leading: const Icon(Icons.account_circle),
              title: const Text('Account'),
              subtitle: Text('${user.email}\nCoins and badges are backed up online.'),
              isThreeLine: true,
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Log out'),
              onTap: () => _logOut(context, ref),
            ),
            ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
              title: Text('Delete account', style: TextStyle(color: Theme.of(context).colorScheme.error)),
              subtitle: const Text('Remove your account and its data for good'),
              onTap: () => _deleteAccount(context, ref),
            ),
          ] else if (online) ...[
            ListTile(
              leading: const Icon(Icons.cloud_upload_outlined),
              title: const Text('Playing as a guest'),
              subtitle: const Text('Sign up or log in to back up your coins and join the leaderboard.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/login'),
            ),
          ],
          if (user != null || online) const Divider(),
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Nickname'),
            subtitle: Text(settings.playerName),
            trailing: const Icon(Icons.edit),
            onTap: () => _editName(context, ref),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Difficulty (applies to new games)'),
                const SizedBox(height: 8),
                SegmentedButton<Difficulty>(
                  segments: [for (final d in Difficulty.values) ButtonSegment(value: d, label: Text(d.label))],
                  selected: {settings.difficulty},
                  onSelectionChanged: (s) =>
                      ref.read(settingsProvider.notifier).update(settings.copyWith(difficulty: s.first)),
                ),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Reset game data'),
            subtitle: const Text('Delete all saved games and scores'),
            onTap: () => _reset(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy policy'),
            subtitle: const Text('What we collect and how to delete it'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showPrivacyPolicy(context),
          ),
          const AboutListTile(
            icon: Icon(Icons.info_outline),
            applicationName: 'EconPlay',
            applicationVersion: kAppVersion,
            aboutBoxChildren: [
              Text(
                'Economics learning games.\n'
                'Developed by Purvansh Gupta\n\n'
                'Works offline. Guests\' data never leaves this phone. With an account, '
                'your nickname, coins, badges and game scores are backed up to the cloud.',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Asks for a new nickname. It owns its text controller, so the controller is
/// disposed only after the dialog has fully closed.
class _NicknameDialog extends StatefulWidget {
  const _NicknameDialog({required this.initial});

  final String initial;

  @override
  State<_NicknameDialog> createState() => _NicknameDialogState();
}

class _NicknameDialogState extends State<_NicknameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nickname'),
      content: TextField(controller: _controller, maxLength: 20, autofocus: true),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, _controller.text.trim()), child: const Text('Save')),
      ],
    );
  }
}
