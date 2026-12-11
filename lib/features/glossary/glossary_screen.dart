import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/widgets/game_icons.dart';
import '../home/planned_games.dart';

/// One glossary entry, from `assets/content/glossary.json`.
class GlossaryTerm {
  const GlossaryTerm({required this.term, required this.meaning, required this.game});

  final String term;
  final String meaning;

  /// Which game the term comes from (used to show the game's icon).
  final String game;
}

final glossaryProvider = FutureProvider<List<GlossaryTerm>>((ref) async {
  try {
    final list = jsonDecode(await rootBundle.loadString('assets/content/glossary.json')) as List<dynamic>;
    final terms = [
      for (final t in list.cast<Map<String, dynamic>>())
        GlossaryTerm(
          term: (t['term'] as String?) ?? '',
          meaning: (t['meaning'] as String?) ?? '',
          game: (t['game'] as String?) ?? '',
        ),
    ]..sort((a, b) => a.term.toLowerCase().compareTo(b.term.toLowerCase()));
    return terms;
  } catch (e) {
    debugPrint('Could not load glossary: $e');
    return const [];
  }
});

/// A searchable list of the economics words used in the games.
class GlossaryScreen extends ConsumerStatefulWidget {
  const GlossaryScreen({super.key});

  @override
  ConsumerState<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends ConsumerState<GlossaryScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final terms = ref.watch(glossaryProvider);
    final iconByGame = {for (final g in plannedGames) g.id: gameIcon(g.iconName)};

    return Scaffold(
      appBar: AppBar(title: const Text('Glossary')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              decoration: const InputDecoration(hintText: 'Search a word', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: terms.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const Center(child: Text('Could not load the glossary.')),
              data: (all) {
                final shown = all
                    .where((t) => _query.isEmpty || '${t.term} ${t.meaning}'.toLowerCase().contains(_query))
                    .toList();
                if (shown.isEmpty) return const Center(child: Text('No matching words.'));
                return ListView.separated(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + MediaQuery.paddingOf(context).bottom),
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final t = shown[i];
                    return Card(
                      child: ExpansionTile(
                        shape: const Border(),
                        leading: Icon(iconByGame[t.game] ?? Icons.bar_chart),
                        title: Text(t.term),
                        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        expandedAlignment: Alignment.centerLeft,
                        children: [Text(t.meaning)],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
