import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/rewards/achievement.dart';
import '../../shared/application/rewards_controller.dart';
import '../../shared/widgets/reward_widgets.dart';

/// All badges, earned and locked, plus a summary of the player's rewards and
/// how coins are earned.
class BadgesScreen extends ConsumerWidget {
  const BadgesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider);
    final rules = ref.watch(rewardRulesProvider);
    final level = rules.levelOf(wallet.xp);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Rewards & badges')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                _Stat(icon: const CoinIcon(size: 28), value: wallet.coins, label: 'Coins'),
                const SizedBox(width: 8),
                _Stat(
                  icon: Icon(Icons.trending_up, color: scheme.primary, size: 28),
                  value: level.level,
                  label: 'Level',
                ),
                const SizedBox(width: 8),
                _Stat(
                  icon: const Icon(Icons.local_fire_department, color: Color(0xFFF97316), size: 28),
                  value: wallet.streak,
                  label: 'Day streak',
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Badges (${wallet.achievements.length} of ${allAchievements.length})', style: text.titleMedium),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: allAchievements.length,
              // Tile height grows with the phone's text size, so big fonts don't overflow.
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 180,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                mainAxisExtent: MediaQuery.textScalerOf(context).scale(200),
              ),
              itemBuilder: (context, i) {
                final a = allAchievements[i];
                final got = wallet.achievements.contains(a.id);
                return Card(
                  color: got ? scheme.primaryContainer : scheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          got ? achievementIcon(a.iconName) : Icons.lock_outline,
                          size: 36,
                          color: got ? scheme.onPrimaryContainer : scheme.outline,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          a.title,
                          style: text.titleSmall,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          a.description,
                          style: text.bodySmall,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          got ? 'Earned ✓' : '+${a.bonusCoins} coins',
                          style: text.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('How to earn coins', style: text.titleMedium),
                    const SizedBox(height: 8),
                    _Rule('Finish a game (win or lose)', '+${rules.finishCoins}'),
                    _Rule('Win a game', '+${rules.winCoins}'),
                    _Rule('Score points', '+1 per ${rules.scorePerCoin.round()} (max ${rules.maxScoreCoins})'),
                    _Rule('First win in each game', '+${rules.firstWinCoins}'),
                    _Rule('Normal / Hard difficulty', '×${rules.normalMultiplier} / ×${rules.hardMultiplier}'),
                    _Rule('Daily bonus', '+${rules.dailyBaseCoins} × streak day'),
                    _Rule('Unlock a badge', 'bonus coins'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final Widget icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          children: [
            icon,
            const SizedBox(height: 6),
            AnimatedCount(value: value, style: Theme.of(context).textTheme.headlineSmall),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    ),
  );
}

class _Rule extends StatelessWidget {
  const _Rule(this.what, this.coins);

  final String what;
  final String coins;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        const Icon(Icons.check, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(what)),
        Text(coins, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );
}
