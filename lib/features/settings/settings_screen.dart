import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/engine/game_config.dart';
import '../../shared/application/rewards_controller.dart';

/// Name, difficulty, reset data and about.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _editName(BuildContext context, WidgetRef ref) async {
    final settings = ref.read(settingsProvider);
    final controller = TextEditingController(text: settings.playerName);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nickname'),
        content: TextField(controller: controller, maxLength: 20, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.isNotEmpty) {
      await ref.read(settingsProvider.notifier).update(settings.copyWith(playerName: name));
    }
  }

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber),
        title: const Text('Delete all game history?'),
        content: const Text(
          'Every saved game, score, coin and badge on this phone will be deleted. '
          'Export your data from Data Detective first if you want to keep it.',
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
    ref.invalidate(progressProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Game history deleted')));
    }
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
          ] else
            ListTile(
              leading: const Icon(Icons.cloud_upload_outlined),
              title: const Text('Playing as a guest'),
              subtitle: Text(
                online
                    ? 'Sign up or log in to back up your coins and join the leaderboard.'
                    : 'Online accounts are off in this build.',
              ),
              trailing: online ? const Icon(Icons.chevron_right) : null,
              onTap: online ? () => context.push('/login') : null,
            ),
          const Divider(),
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
                  segments: [
                    for (final d in Difficulty.values) ButtonSegment(value: d, label: Text(d.label)),
                  ],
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
          const AboutListTile(
            icon: Icon(Icons.info_outline),
            applicationName: 'EconPlay',
            applicationVersion: kAppVersion,
            aboutBoxChildren: [
              Text(
                'Economics learning games.\n'
                'Game design: Purvansh Gupta\n'
                'Mentor & lead developer: Sachin Kumar\n\n'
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
