import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../shared/application/review_controller.dart';
import '../../shared/widgets/optimized_answer_view.dart';

/// The saved optimized answer of a game's LAST finished session, opened from
/// the game's card on Home ("See the optimized answer").
class ReviewScreen extends ConsumerWidget {
  const ReviewScreen({super.key, required this.gameId});

  final String gameId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedReviewsProvider)[gameId];
    final title = ref.read(gameRegistryProvider).byId(gameId)?.info.title ?? 'Game';

    return Scaffold(
      appBar: AppBar(title: Text('$title: optimized answer')),
      body: saved == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline, size: 48),
                    const SizedBox(height: 12),
                    const Text('Finish this game once to see the optimized answer.', textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => context.pushReplacement('/game/$gameId/intro'),
                      child: const Text('Play now'),
                    ),
                  ],
                ),
              ),
            )
          : OptimizedAnswerView(review: saved.latest, header: 'From your last game'),
    );
  }
}
