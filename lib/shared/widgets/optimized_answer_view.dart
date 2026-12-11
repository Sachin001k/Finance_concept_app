import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/engine/play_review.dart';

/// A score the way the player sees it: ₹ for Startup Stall, points elsewhere
/// (whole numbers stay whole, others get one decimal).
String formatReviewScore(PlayReview r, double v) {
  if (r.scoreUnit == ScoreUnit.rupees) return v < 0 ? '−${formatRupees(-v)}' : formatRupees(v);
  return v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
}

/// The "Optimized answer" tab: the optimality score, the best plan, tips to
/// improve, the lesson behind the mistakes, and a turn-by-turn comparison.
class OptimizedAnswerView extends StatelessWidget {
  const OptimizedAnswerView({super.key, required this.review, this.header});

  final PlayReview review;

  /// Optional line above everything, e.g. "From your last game".
  final String? header;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + bottom),
      children: [
        if (header != null) ...[
          Text(header!, style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(height: 8),
        ],
        OptimalityCard(review: review),
        const SizedBox(height: 16),
        _Section(
          icon: Icons.auto_awesome,
          title: 'The optimized answer',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(review.bestPlan, style: text.bodyLarge),
              const SizedBox(height: 8),
              Text(review.howBestWasFound, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ),
        ),
        if (review.tips.isNotEmpty)
          _Section(
            icon: Icons.tips_and_updates_outlined,
            title: 'How to improve',
            child: Column(
              children: [
                for (final tip in review.tips)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.arrow_right, color: scheme.primary),
                        const SizedBox(width: 4),
                        Expanded(child: Text(tip, style: text.bodyMedium)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (review.lesson.isNotEmpty)
          Card(
            color: scheme.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.school_outlined, color: scheme.onTertiaryContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          // A perfect game had no mistakes, so show the idea itself.
                          review.optimality >= 99.95 ? 'The idea behind it' : 'What your mistakes teach',
                          style: text.titleSmall?.copyWith(color: scheme.onTertiaryContainer),
                        ),
                        const SizedBox(height: 4),
                        Text(review.lesson, style: text.bodyMedium?.copyWith(color: scheme.onTertiaryContainer)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (review.steps.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Turn by turn', style: text.titleMedium),
          const SizedBox(height: 8),
          for (final step in review.steps) _StepCard(step: step),
        ],
      ],
    );
  }
}

/// The big optimality score: a ring with the percentage and the two scores.
class OptimalityCard extends StatelessWidget {
  const OptimalityCard({super.key, required this.review, this.onTap});

  final PlayReview review;

  /// When set (on the Results tab), the card becomes a button.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final o = review.optimality;
    return Card(
      color: scheme.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              SizedBox(
                width: 76,
                height: 76,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: o / 100,
                      strokeWidth: 8,
                      backgroundColor: scheme.surface,
                      semanticsLabel: 'Optimality',
                      semanticsValue: formatPercent(o),
                    ),
                    Center(
                      child: FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Text(
                            formatPercent(o),
                            style: text.titleMedium?.copyWith(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Optimality score', style: text.labelLarge?.copyWith(color: scheme.onPrimaryContainer)),
                    Text(review.grade, style: text.titleLarge?.copyWith(color: scheme.onPrimaryContainer)),
                    const SizedBox(height: 4),
                    Text(
                      'You: ${formatReviewScore(review, review.yourScore)} · '
                      'Best possible: ${formatReviewScore(review, review.bestScore)}',
                      style: text.bodyMedium?.copyWith(color: scheme.onPrimaryContainer),
                    ),
                    if (onTap != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Tap to see the optimized answer',
                        style: text.labelMedium?.copyWith(
                          color: scheme.onPrimaryContainer,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, required this.child});

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: text.titleMedium)),
              ],
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

/// One turn: your move vs the best move, with a tick when they match.
class _StepCard extends StatelessWidget {
  const _StepCard({required this.step});

  final ReviewStep step;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final label = text.labelMedium?.copyWith(color: scheme.onSurfaceVariant);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(step.label, style: text.titleSmall)),
                Icon(
                  step.matchedBest ? Icons.check_circle : Icons.compare_arrows,
                  size: 18,
                  color: step.matchedBest ? AppTheme.win : scheme.onSurfaceVariant,
                  semanticLabel: step.matchedBest ? 'Same as the best move' : 'Different from the best move',
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('You', style: label),
            Text(step.yourMove, style: text.bodyMedium),
            const SizedBox(height: 4),
            Text('Best', style: label),
            Text(step.bestMove, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            if (step.note != null && step.note!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(step.note!, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }
}
