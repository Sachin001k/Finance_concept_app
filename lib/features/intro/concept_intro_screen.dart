import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../shared/widgets/game_icons.dart';

/// One swipe card: an icon, a title and a short explanation.
class ConceptCard {
  const ConceptCard({required this.icon, required this.title, required this.body});

  final String icon;
  final String title;
  final String body;
}

/// A game's intro: the goal (how to win / lose) plus its cards.
class ConceptIntro {
  const ConceptIntro({required this.goal, required this.cards});

  final String goal;
  final List<ConceptCard> cards;
}

/// All intros from `assets/content/concept_cards.json`, keyed by game id.
/// A broken file gives an empty map, and the game then starts without an intro.
final conceptIntrosProvider = FutureProvider<Map<String, ConceptIntro>>((ref) async {
  try {
    final json = jsonDecode(await rootBundle.loadString('assets/content/concept_cards.json')) as Map<String, dynamic>;
    return {
      for (final MapEntry(:key, :value) in json.entries)
        key: ConceptIntro(
          goal: (value['goal'] as String?) ?? '',
          cards: [
            for (final c in (value['cards'] as List? ?? const []).cast<Map<String, dynamic>>())
              ConceptCard(
                icon: (c['icon'] as String?) ?? '',
                title: (c['title'] as String?) ?? '',
                body: (c['body'] as String?) ?? '',
              ),
          ],
        ),
    };
  } catch (e) {
    debugPrint('Could not load concept cards: $e');
    return const {};
  }
});

IconData _cardIcon(String name) => switch (name) {
  'clock' => Icons.schedule,
  'scale' => Icons.balance,
  'shield' => Icons.shield,
  'trophy' => Icons.emoji_events,
  'down' => Icons.trending_down,
  'up' => Icons.trending_up,
  'bolt' => Icons.bolt,
  'home' => Icons.home_work,
  'cup' => Icons.local_drink,
  'weather' => Icons.wb_sunny,
  'medal' => Icons.workspace_premium,
  'handshake' => Icons.handshake,
  'steps' => Icons.format_list_numbered,
  'percent' => Icons.percent,
  'work' => Icons.work,
  'thermostat' => Icons.thermostat,
  _ => gameIcon(name),
};

/// Swipe through 3–5 cards that explain the economics idea, then start the game.
class ConceptIntroScreen extends ConsumerStatefulWidget {
  const ConceptIntroScreen({super.key, required this.gameId});

  final String gameId;

  @override
  ConsumerState<ConceptIntroScreen> createState() => _ConceptIntroScreenState();
}

class _ConceptIntroScreenState extends ConsumerState<ConceptIntroScreen> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  bool _starting = false;

  /// Opens the game once, even if Skip / Start is tapped twice quickly.
  void _start() {
    if (_starting) return;
    _starting = true;
    context.pushReplacement('/game/${widget.gameId}/play');
  }

  @override
  Widget build(BuildContext context) {
    final intros = ref.watch(conceptIntrosProvider);
    final entry = ref.watch(gameRegistryProvider).byId(widget.gameId);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final title = entry?.info.title ?? 'How it works';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [TextButton(onPressed: _start, child: const Text('Skip'))],
      ),
      body: intros.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: FilledButton(onPressed: _start, child: const Text('Start game')),
        ),
        data: (all) {
          final intro = all[widget.gameId];
          if (intro == null || intro.cards.isEmpty) {
            return Center(
              child: FilledButton(onPressed: _start, child: const Text('Start game')),
            );
          }
          final last = _page == intro.cards.length - 1;
          return SafeArea(
            child: Column(
              children: [
                // The goal is always on top: players should know how to win or lose before starting.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Card(
                    color: scheme.tertiaryContainer,
                    child: ListTile(
                      leading: Icon(Icons.flag, color: scheme.onTertiaryContainer),
                      title: Text('Goal', style: TextStyle(color: scheme.onTertiaryContainer)),
                      subtitle: Text(intro.goal, style: TextStyle(color: scheme.onTertiaryContainer)),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: intro.cards.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (context, i) {
                      final c = intro.cards[i];
                      return AnimatedBuilder(
                        animation: _pages,
                        builder: (context, child) {
                          // Cards shrink a little as they slide away, for a lively feel.
                          final offset = _pages.hasClients && _pages.position.haveDimensions
                              ? (_pages.page! - i).abs()
                              : (i == _page ? 0.0 : 1.0);
                          return Transform.scale(scale: 1 - (offset * 0.1).clamp(0, 0.1), child: child);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Card(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  CircleAvatar(
                                    radius: 44,
                                    backgroundColor: scheme.primaryContainer,
                                    child: Icon(_cardIcon(c.icon), size: 44, color: scheme.onPrimaryContainer),
                                  ),
                                  const SizedBox(height: 20),
                                  Text(c.title, style: text.headlineSmall, textAlign: TextAlign.center),
                                  const SizedBox(height: 12),
                                  Text(c.body, style: text.bodyLarge, textAlign: TextAlign.center),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < intro.cards.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: i == _page ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _page ? scheme.primary : scheme.outlineVariant,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: last
                          ? _start
                          : () => _pages.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                      icon: Icon(last ? Icons.play_arrow : Icons.arrow_forward),
                      label: Text(last ? 'Start game' : 'Next (${_page + 1}/${intro.cards.length})'),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
