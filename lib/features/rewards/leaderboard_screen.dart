import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../data/cloud/cloud_sync.dart';
import '../../shared/application/rewards_controller.dart';

/// Top players by XP (nicknames only). Needs an account, because it comes
/// from the cloud.
final leaderboardProvider = FutureProvider.autoDispose<List<LeaderboardRow>>((ref) async {
  final user = ref.watch(accountProvider);
  if (user == null) return const [];
  return ref.read(cloudSyncProvider).leaderboard(user.id);
});

class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(accountProvider);
    final rows = ref.watch(leaderboardProvider);
    final rules = ref.watch(rewardRulesProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    Widget message(IconData icon, String title, String body, {Widget? action}) => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: scheme.primary),
            const SizedBox(height: 12),
            Text(title, style: text.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(body, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 16), action],
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Leaderboard')),
      body: user == null
          ? message(
              Icons.leaderboard,
              'Log in to join the leaderboard',
              'Create a free account to see how your XP compares with other players.',
              action: FilledButton(onPressed: () => context.push('/login'), child: const Text('Log in or sign up')),
            )
          : rows.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => message(Icons.cloud_off, 'Could not load', 'Check your internet and try again.'),
              data: (list) => list.isEmpty
                  ? message(Icons.cloud_off, 'Nothing here yet', 'Play a game, or check your internet connection.')
                  : RefreshIndicator(
                      onRefresh: () => ref.refresh(leaderboardProvider.future),
                      child: ListView.separated(
                        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final r = list[i];
                          final medal = switch (i) {
                            0 => '🥇',
                            1 => '🥈',
                            2 => '🥉',
                            _ => '${i + 1}',
                          };
                          return Card(
                            color: r.isMe ? scheme.primaryContainer : null,
                            child: ListTile(
                              leading: CircleAvatar(child: Text(medal)),
                              title: Text(r.isMe ? '${r.nickname} (you)' : r.nickname),
                              subtitle: Text('Level ${rules.levelOf(r.xp).level} · ${r.gamesWon} games won'),
                              trailing: Text('${r.xp} XP', style: text.titleSmall),
                            ),
                          );
                        },
                      ),
                    ),
            ),
    );
  }
}
