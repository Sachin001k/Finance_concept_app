import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/rewards/achievement.dart';
import '../../core/rewards/reward_engine.dart';
import '../../data/models/session_record.dart';
import '../../data/repositories/review_repository.dart';
import '../../shared/application/review_controller.dart';
import '../../shared/application/rewards_controller.dart';
import '../../shared/widgets/game_icons.dart';
import '../../shared/widgets/reward_widgets.dart';
import 'planned_games.dart';

/// The game grid with the player's rewards on top: level, coins, streak,
/// daily bonus and badges.
/// True for a moment after a game card is tapped, so a quick double tap
/// doesn't open the same game twice.
bool _opening = false;

void _openOnce(void Function() open) {
  if (_opening) return;
  _opening = true;
  open();
  Future<void>.delayed(const Duration(milliseconds: 600), () => _opening = false);
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final registry = ref.watch(gameRegistryProvider);
    final progress = ref.watch(progressProvider).value ?? const <String, GameProgress>{};
    final wallet = ref.watch(walletProvider);
    final user = ref.watch(accountProvider);
    final reviews = ref.watch(savedReviewsProvider);
    final text = Theme.of(context).textTheme;
    final name = settings.playerName.isEmpty ? 'there' : settings.playerName;

    return Scaffold(
      appBar: AppBar(
        title: const Text('EconPlay'),
        actions: [
          CoinPill(coins: wallet.coins, onTap: () => context.push('/badges')),
          // Data Detective (/data) is hidden until its sprint (S5) is built.
          IconButton(
            tooltip: 'Glossary',
            icon: const Icon(Icons.menu_book),
            onPressed: () => context.push('/glossary'),
          ),
          IconButton(tooltip: 'Settings', icon: const Icon(Icons.settings), onPressed: () => context.push('/settings')),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            sliver: SliverList.list(
              children: [
                _PlayerCard(name: name, signedIn: user != null),
                const SizedBox(height: 12),
                const _DailyBonusCard(),
                const SizedBox(height: 12),
                const _BadgeStrip(),
                const SizedBox(height: 20),
                Text('Games', style: text.titleLarge),
                const SizedBox(height: 4),
                Text('Every choice has a cost — can you find the best one?', style: text.bodyMedium),
              ],
            ),
          ),
          SliverPadding(
            // + the navigation bar's height, so the last card isn't hidden behind it.
            padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + MediaQuery.paddingOf(context).bottom),
            sliver: SliverList.separated(
              itemCount: plannedGames.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final planned = plannedGames[i];
                final playable = registry.byId(planned.id) != null;
                return _GameCard(
                  planned: planned,
                  playable: playable,
                  progress: progress[planned.id],
                  review: reviews[planned.id],
                  onTap: playable ? () => _openOnce(() => context.push('/game/${planned.id}/intro')) : null,
                  onReview: () => _openOnce(() => context.push('/game/${planned.id}/review')),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Greeting, level with an XP bar, streak, and links to badges / leaderboard.
class _PlayerCard extends ConsumerWidget {
  const _PlayerCard({required this.name, required this.signedIn});

  final String name;
  final bool signedIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider);
    final rules = ref.watch(rewardRulesProvider);
    // The leaderboard needs online accounts (Supabase); hide it when they're off.
    final online = ref.watch(authServiceProvider).isConfigured;
    final level = rules.levelOf(wallet.xp);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final on = scheme.onPrimary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(colors: [scheme.primary, Color.lerp(scheme.primary, scheme.tertiary, 0.55)!]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: on.withValues(alpha: 0.2),
                child: Text(
                  'L${level.level}',
                  style: text.titleMedium?.copyWith(color: on, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Hi, $name 👋', style: text.titleLarge?.copyWith(color: on)),
                    Text(
                      signedIn ? 'Level ${level.level} · progress saved online' : 'Level ${level.level} · guest',
                      style: text.bodySmall?.copyWith(color: on.withValues(alpha: 0.9)),
                    ),
                  ],
                ),
              ),
              if (wallet.streak > 0)
                Tooltip(
                  message: '${wallet.streak}-day streak',
                  child: Row(
                    children: [
                      const Icon(Icons.local_fire_department, color: Color(0xFFFFB74D)),
                      Text('${wallet.streak}', style: text.titleMedium?.copyWith(color: on)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TweenAnimationBuilder<double>(
            tween: Tween(end: level.progress),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: v,
                minHeight: 10,
                color: const Color(0xFFFFD54F),
                backgroundColor: on.withValues(alpha: 0.25),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${level.xpIntoLevel} / ${level.xpForNextLevel} XP to level ${level.level + 1}',
            style: text.labelMedium?.copyWith(color: on),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _CardButton(
                icon: Icons.military_tech,
                label: 'Badges ${wallet.achievements.length}/${allAchievements.length}',
                onTap: () => context.push('/badges'),
              ),
              if (online) ...[
                const SizedBox(width: 8),
                _CardButton(icon: Icons.leaderboard, label: 'Leaderboard', onTap: () => context.push('/leaderboard')),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _CardButton extends StatelessWidget {
  const _CardButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final on = Theme.of(context).colorScheme.onPrimary;
    return Expanded(
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: on,
          side: BorderSide(color: on.withValues(alpha: 0.6)),
          minimumSize: const Size(0, 48),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// "Daily bonus" — tap to collect coins once a day; claiming on back-to-back
/// days grows the streak and the bonus.
class _DailyBonusCard extends ConsumerStatefulWidget {
  const _DailyBonusCard();

  @override
  ConsumerState<_DailyBonusCard> createState() => _DailyBonusCardState();
}

class _DailyBonusCardState extends ConsumerState<_DailyBonusCard> {
  bool _celebrate = false;

  Future<void> _claim() async {
    final result = await ref.read(walletProvider.notifier).claimDaily();
    if (!mounted || result.coinsEarned == 0) return;
    setState(() => _celebrate = true);
    _showRewardSnack(context, result);
    await Future<void>.delayed(const Duration(milliseconds: 1900));
    if (mounted) setState(() => _celebrate = false);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(walletProvider); // rebuild after claiming
    final controller = ref.read(walletProvider.notifier);
    final canClaim = controller.canClaimDaily;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Card(
          color: canClaim ? scheme.tertiaryContainer : scheme.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                AnimatedRotation(
                  turns: canClaim ? 0 : 1,
                  duration: const Duration(milliseconds: 600),
                  child: Icon(
                    canClaim ? Icons.card_giftcard : Icons.check_circle,
                    size: 36,
                    color: canClaim ? scheme.onTertiaryContainer : scheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(canClaim ? 'Daily bonus ready!' : 'Daily bonus collected', style: text.titleSmall),
                      Text(
                        canClaim
                            ? 'Come back every day to grow your streak and your bonus.'
                            : 'Come back tomorrow to keep your streak going.',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (canClaim)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: _claim,
                    icon: const CoinIcon(size: 18),
                    label: Text('+${controller.dailyPreview}'),
                  ),
              ],
            ),
          ),
        ),
        if (_celebrate) const Positioned.fill(child: ConfettiBurst(pieces: 30)),
      ],
    );
  }
}

/// A row of badge icons: earned ones in colour, locked ones greyed out.
class _BadgeStrip extends ConsumerWidget {
  const _BadgeStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earned = ref.watch(walletProvider).achievements;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: allAchievements.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final a = allAchievements[i];
          final got = earned.contains(a.id);
          return Tooltip(
            message: got ? '${a.title} — earned' : '${a.title} (locked): ${a.description}',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.push('/badges'),
              child: CircleAvatar(
                radius: 28,
                backgroundColor: got ? scheme.primaryContainer : scheme.surfaceContainerHighest,
                child: Icon(
                  got ? achievementIcon(a.iconName) : Icons.lock_outline,
                  color: got ? scheme.onPrimaryContainer : scheme.outline,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A short "+15 coins" message, naming any new badge or level.
void _showRewardSnack(BuildContext context, RewardResult r) {
  final extras = [
    for (final a in r.newAchievements) 'Badge: ${a.title}',
    if (r.leveledUpTo != null) 'Level ${r.leveledUpTo}!',
  ].join(' · ');
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          const CoinIcon(size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text('+${r.coinsEarned} coins${extras.isEmpty ? '' : '  ·  $extras'}')),
        ],
      ),
    ),
  );
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.planned,
    required this.playable,
    this.progress,
    this.review,
    this.onTap,
    this.onReview,
  });

  final PlannedGame planned;
  final bool playable;
  final GameProgress? progress;

  /// The saved optimized answer (null until the game has been finished once).
  final SavedReview? review;
  final VoidCallback? onTap;
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final p = progress;

    return Opacity(
      opacity: playable ? 1 : 0.6,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Hero(
                  tag: 'game-icon-${planned.id}',
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: playable ? scheme.primaryContainer : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      gameIcon(planned.iconName),
                      size: 30,
                      color: playable ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(planned.title, style: text.titleMedium),
                      const SizedBox(height: 2),
                      Text(planned.concept, style: text.bodySmall),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: playable
                            ? [
                                _Pill(icon: Icons.replay, label: 'Played ${p?.played ?? 0}'),
                                if (p?.bestScore != null)
                                  _Pill(icon: Icons.star, label: 'Best ${p!.bestScore!.round()}'),
                                if (p?.won ?? false)
                                  const _Pill(icon: Icons.emoji_events, label: 'Won')
                                else
                                  const _Pill(icon: Icons.card_giftcard, label: 'First-win bonus'),
                                if (review != null)
                                  _Pill(
                                    icon: Icons.auto_awesome,
                                    label: '${formatPercent(review!.bestOptimality)} optimal',
                                  ),
                              ]
                            : [const _Pill(icon: Icons.lock_clock, label: 'Coming soon')],
                      ),
                      // Only after the game has been played once.
                      if (playable && review != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: TextButton.icon(
                            style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                            onPressed: onReview,
                            icon: const Icon(Icons.lightbulb_outline, size: 18),
                            label: const Text('See the optimized answer'),
                          ),
                        ),
                    ],
                  ),
                ),
                if (playable) Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small label with an icon (icons + words, never colour alone).
class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: scheme.onSecondaryContainer),
          const SizedBox(width: 4),
          // Flexible + ellipsis: a long label shrinks instead of overflowing a narrow card.
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}
