import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/engine/chart_series.dart';
import '../../core/engine/game_outcome.dart';
import '../../shared/application/game_controller.dart';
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

    final won = outcome.type == OutcomeType.win;
    final color = won ? AppTheme.win : AppTheme.lose;
    final groups = <String, List<ChartSeries>>{};
    for (final s in game.charts(state.history)) {
      groups.putIfAbsent(s.group, () => []).add(s);
    }

    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, title: Text(game.info.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Icon(won ? Icons.emoji_events : Icons.sentiment_dissatisfied, size: 64, color: color),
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
    );
  }
}
