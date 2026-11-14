import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../data/models/session_record.dart';
import '../../shared/widgets/game_icons.dart';
import 'planned_games.dart';

/// The game grid: every game with its progress (played / best / won).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final registry = ref.watch(gameRegistryProvider);
    final progress = ref.watch(progressProvider).value ?? const <String, GameProgress>{};
    final text = Theme.of(context).textTheme;
    final name = settings.playerName.isEmpty ? 'there' : settings.playerName;

    return Scaffold(
      appBar: AppBar(
        title: const Text('EconPlay'),
        actions: [
          IconButton(
            tooltip: 'Data Detective',
            icon: const Icon(Icons.insights),
            onPressed: () => context.push('/data'),
          ),
          IconButton(
            tooltip: 'Glossary',
            icon: const Icon(Icons.menu_book),
            onPressed: () => context.push('/glossary'),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hi, $name 👋', style: text.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    'Pick a game. Every choice has a cost — can you find the best one?',
                    style: text.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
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
                  onTap: playable ? () => context.push('/game/${planned.id}/intro') : null,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.planned, required this.playable, this.progress, this.onTap});

  final PlannedGame planned;
  final bool playable;
  final GameProgress? progress;
  final VoidCallback? onTap;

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
                Container(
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
                                if (p?.won ?? false) const _Pill(icon: Icons.emoji_events, label: 'Won'),
                              ]
                            : [_Pill(icon: Icons.lock_clock, label: 'Coming soon')],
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
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSecondaryContainer),
          ),
        ],
      ),
    );
  }
}
