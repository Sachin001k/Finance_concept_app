import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/engine/chart_series.dart';
import '../../core/engine/game_outcome.dart';
import '../../core/rewards/reward_engine.dart';
import '../../shared/application/game_controller.dart';
import '../../shared/application/review_controller.dart';
import '../../shared/application/rewards_controller.dart';
import '../../shared/widgets/optimized_answer_view.dart';
import '../../shared/widgets/reward_widgets.dart';
import '../../shared/charts/econ_bar_chart.dart';
import '../../shared/charts/econ_line_chart.dart';

/// End of a game: win/lose, score, what happened, the economics lesson and
/// charts of the whole session.
class ResultsScreen extends ConsumerWidget {
  const ResultsScreen({super.key, required this.gameId, required this.sessionId});

  final String gameId;
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameControllerProvider);
    final game = ref.read(gameControllerProvider.notifier).game;
    final outcome = state?.outcome;
    final text = Theme.of(context).textTheme;

    // Opened without a finished game in memory (e.g. after an app restart).
    if (state == null || outcome == null || game == null || state.sessionId != sessionId) {
      return Scaffold(
        appBar: AppBar(title: const Text('Results')),
        body: Center(
          child: FilledButton(onPressed: () => context.go('/'), child: const Text('Back to games')),
        ),
      );
    }

    final reward = ref.watch(lastRewardProvider);
    final rewardResult = reward?.sessionId == sessionId ? reward!.result : null;
    final won = outcome.type == OutcomeType.win;
    final color = won ? AppTheme.win : AppTheme.lose;
    final groups = <String, List<ChartSeries>>{};
    for (final s in game.chartsFor(state.history)) {
      groups.putIfAbsent(s.group, () => []).add(s);
    }
    // The optimized answer was worked out when the game ended; if it is
    // missing (e.g. saving failed), work it out now.
    final saved = ref.watch(lastReviewProvider);
    final review = saved?.sessionId == sessionId ? saved!.review : game.reviewFor(state.history);

    // Results is reached with `go`, so it is the only page on the stack:
    // without this, Android's back button would close the app.
    // Two tabs: what happened in your game, and the optimized answer.
    return DefaultTabController(
      length: 2,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) context.go('/');
        },
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text(game.info.title),
            bottom: const TabBar(
              tabs: [
                Tab(icon: Icon(Icons.flag_outlined), text: 'Your game'),
                Tab(icon: Icon(Icons.auto_awesome), text: 'Optimized answer'),
              ],
            ),
          ),
          body: SafeArea(
            top: false,
            child: Stack(
              children: [
                TabBarView(
                  children: [
                    ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.3, end: 1),
                          duration: const Duration(milliseconds: 800),
                          curve: Curves.elasticOut,
                          builder: (context, v, child) => Transform.scale(scale: v, child: child),
                          child: Icon(won ? Icons.emoji_events : Icons.sentiment_dissatisfied, size: 72, color: color),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          won ? 'You won!' : 'Game over',
                          style: text.headlineMedium?.copyWith(color: color),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text('Score ${outcome.score.round()}', style: text.titleLarge, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        Text(outcome.summary, style: text.bodyLarge, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        // A teaser for the second tab: tap to open it.
                        Builder(
                          builder: (context) => OptimalityCard(
                            review: review,
                            onTap: () => DefaultTabController.of(context).animateTo(1),
                          ),
                        ),
                        if (!won) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Every try teaches you something — have another go!',
                            style: text.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                        ],
                        const SizedBox(height: 16),
                        if (rewardResult != null) ...[_RewardCard(result: rewardResult), const SizedBox(height: 16)],
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.lightbulb_outline),
                            title: const Text('What this teaches'),
                            subtitle: Text(outcome.learningLine),
                          ),
                        ),
                        for (final MapEntry(key: title, value: g) in groups.entries) ...[
                          const SizedBox(height: 24),
                          if (g.first.kind == ChartKind.bar)
                            EconBarChart(series: g, title: title)
                          else
                            EconLineChart(series: g, title: title),
                        ],
                        const SizedBox(height: 24),
                        FilledButton.icon(
                          onPressed: () => context.go('/game/$gameId/play'),
                          icon: const Icon(Icons.replay),
                          label: const Text('Play again'),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(onPressed: () => context.go('/'), child: const Text('Back to games')),
                      ],
                    ),
                    OptimizedAnswerView(review: review),
                  ],
                ),
                if (won || (rewardResult?.leveledUpTo != null)) const Positioned.fill(child: ConfettiBurst(pieces: 60)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "+146 coins" counting up, with the list of how each coin was earned,
/// plus any new badges or level.
class _RewardCard extends StatelessWidget {
  const _RewardCard({required this.result});

  final RewardResult result;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CoinIcon(size: 32),
                const SizedBox(width: 8),
                AnimatedCount(
                  value: result.coinsEarned,
                  prefix: '+',
                  duration: const Duration(milliseconds: 1400),
                  style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, color: scheme.onTertiaryContainer),
                ),
                Text(' coins', style: text.titleMedium?.copyWith(color: scheme.onTertiaryContainer)),
              ],
            ),
            const SizedBox(height: 8),
            for (final line in result.lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(line.label, style: TextStyle(color: scheme.onTertiaryContainer)),
                    ),
                    Text(
                      '+${line.coins}',
                      style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onTertiaryContainer),
                    ),
                  ],
                ),
              ),
            if (result.leveledUpTo != null) ...[
              const SizedBox(height: 12),
              _Banner(icon: Icons.trending_up, text: 'Level up! You reached level ${result.leveledUpTo}.'),
            ],
            for (final a in result.newAchievements) ...[
              const SizedBox(height: 8),
              _Banner(icon: achievementIcon(a.iconName), text: 'New badge: ${a.title} — ${a.description}'),
            ],
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(icon, color: scheme.onPrimaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: scheme.onPrimaryContainer)),
          ),
        ],
      ),
    );
  }
}
