import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/application/game_controller.dart';
import '../../../shared/widgets/game_scaffold.dart';
import '../../../shared/widgets/number_stepper.dart';
import '../../../shared/widgets/turn_result_sheet.dart';
import '../domain/bundle.dart';
import '../domain/island.dart';
import '../domain/trade_action.dart';
import '../domain/trade_deal.dart';
import '../domain/trade_phase.dart';
import '../domain/trade_state.dart';
import 'ppf_chart.dart';

/// Icons for the two goods (always shown next to words, never alone).
const IconData _fishIcon = Icons.set_meal;
const IconData _coconutIcon = Icons.park;

/// Two-Island Trade play screen: live alone, specialise, trade, then review.
class TwoIslandTradeScreen extends ConsumerStatefulWidget {
  const TwoIslandTradeScreen({super.key});

  @override
  ConsumerState<TwoIslandTradeScreen> createState() => _TwoIslandTradeScreenState();
}

class _TwoIslandTradeScreenState extends ConsumerState<TwoIslandTradeScreen> {
  /// Fishing hours being planned for each island (null = not touched yet,
  /// which means "half the day"). Kept between phases as a starting point.
  int? _fishHoursA;
  int? _fishHoursB;

  /// The trade being planned.
  int _fishFromA = 0;
  int _coconutsFromB = 0;

  int _hoursA(TradeState s) => _fishHoursA ?? s.a.hours ~/ 2;
  int _hoursB(TradeState s) => _fishHoursB ?? s.b.hours ~/ 2;

  /// The trade on screen, kept within what each island actually has.
  TradeDeal _deal(TradeState s) => TradeDeal(
    fishFromA: _fishFromA.clamp(0, s.prodA?.fish ?? 0),
    coconutsFromB: _coconutsFromB.clamp(0, s.prodB?.coconuts ?? 0),
  );

  TradeAction _actionFor(TradeState s) => switch (s.phase) {
    TradePhase.autarky || TradePhase.specialise => AllocateAction(fishHoursA: _hoursA(s), fishHoursB: _hoursB(s)),
    TradePhase.trade => ProposeTradeAction(fishFromA: _deal(s).fishFromA, coconutsFromB: _deal(s).coconutsFromB),
    TradePhase.review || TradePhase.finished => const FinishReviewAction(),
  };

  Future<void> _submit(TradeState s) async {
    final title = switch (s.phase) {
      TradePhase.autarky => 'Step 1 done: living alone',
      TradePhase.specialise => 'Step 2 done: specialised',
      _ => 'Trade result',
    };
    final before = ref.read(gameControllerProvider)?.history.length;
    await ref.read(gameControllerProvider.notifier).submit(_actionFor(s));
    final after = ref.read(gameControllerProvider);
    // Invalid move (snackbar already shown) or game over (Results takes over).
    if (!mounted || after == null || after.isOver || after.history.length == before) return;
    await showTurnResultSheet(context, after.lastResult!, title: title);
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(gameControllerProvider);
    if (controller == null || controller.current is! TradeState) return const SizedBox.shrink();
    final s = controller.current as TradeState;
    final deal = _deal(s);

    // What to draw for each island, depending on the phase.
    final (finalA, finalB) = switch (s.phase) {
      TradePhase.trade => (deal.finalA(s.prodA!), deal.finalB(s.prodB!)),
      TradePhase.review || TradePhase.finished => (s.finalA, s.finalB),
      _ => (null, null),
    };

    return GameScaffold(
      title: 'Two-Island Trade',
      turnLabel: 'Step ${s.phase.step} of 4',
      bottom: _bottomButton(s),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _GoalBanner(),
          const SizedBox(height: 12),
          _PhaseStepper(phase: s.phase),
          const SizedBox(height: 12),
          _Instruction(state: s),
          const SizedBox(height: 12),
          ...switch (s.phase) {
            TradePhase.autarky || TradePhase.specialise => [
              _IslandPlanCard(
                island: s.a,
                fishHours: _hoursA(s),
                alone: s.autarkyA,
                onChanged: (v) => setState(() => _fishHoursA = v),
              ),
              const SizedBox(height: 8),
              _IslandPlanCard(
                island: s.b,
                fishHours: _hoursB(s),
                alone: s.autarkyB,
                onChanged: (v) => setState(() => _fishHoursB = v),
              ),
            ],
            TradePhase.trade => [
              _TradeCard(
                state: s,
                deal: deal,
                onFish: (v) => setState(() => _fishFromA = v),
                onCoconuts: (v) => setState(() => _coconutsFromB = v),
              ),
              const SizedBox(height: 8),
              _BetterOffCard(island: s.a, after: finalA!, alone: s.autarkyA!, preview: true),
              const SizedBox(height: 8),
              _BetterOffCard(island: s.b, after: finalB!, alone: s.autarkyB!, preview: true),
            ],
            TradePhase.review || TradePhase.finished => [
              _ReviewBanner(won: s.bothBetterOff),
              const SizedBox(height: 8),
              _BetterOffCard(island: s.a, after: finalA!, alone: s.autarkyA!),
              const SizedBox(height: 8),
              _BetterOffCard(island: s.b, after: finalB!, alone: s.autarkyB!),
            ],
          },
          const SizedBox(height: 16),
          for (final (island, alone, made, after, hours) in [
            (s.a, s.autarkyA, s.prodA, finalA, _hoursA(s)),
            (s.b, s.autarkyB, s.prodB, finalB, _hoursB(s)),
          ])
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${island.name}: what it can make', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    PpfChart(island: island, dots: _dots(s, alone, made, after, island.produce(hours))),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The dots on an island's frontier for the current phase.
  List<PpfDot> _dots(TradeState s, Bundle? alone, Bundle? made, Bundle? after, Bundle plan) => switch (s.phase) {
    TradePhase.autarky => [PpfDot(label: 'Your plan', bundle: plan, shape: PpfDotShape.circle)],
    TradePhase.specialise => [
      PpfDot(label: 'Alone', bundle: alone!, shape: PpfDotShape.circle),
      PpfDot(label: 'New plan', bundle: plan, shape: PpfDotShape.square),
    ],
    _ => [
      PpfDot(label: 'Alone', bundle: alone!, shape: PpfDotShape.circle),
      PpfDot(label: 'Makes', bundle: made!, shape: PpfDotShape.square),
      PpfDot(label: 'After trade', bundle: after!, shape: PpfDotShape.cross),
    ],
  };

  Widget _bottomButton(TradeState s) {
    final (icon, label) = switch (s.phase) {
      TradePhase.autarky => (Icons.check, 'Save life alone'),
      TradePhase.specialise => (Icons.factory_outlined, 'Lock in production'),
      TradePhase.trade => (Icons.handshake, 'Propose trade'),
      TradePhase.review || TradePhase.finished => (Icons.emoji_events, 'See results'),
    };
    return FilledButton.icon(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      onPressed: s.isOver ? null : () => _submit(s),
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

/// Always on screen: what you need to do to win.
class _GoalBanner extends StatelessWidget {
  const _GoalBanner();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.primaryContainer,
      child: ListTile(
        leading: Icon(Icons.flag, color: scheme.onPrimaryContainer),
        title: Text(
          'Goal',
          style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          'After trading, BOTH islands must have at least as many fish and coconuts as they had alone — '
          'and more of at least one.',
          style: TextStyle(color: scheme.onPrimaryContainer),
        ),
      ),
    );
  }
}

/// The step bar: 1 Alone → 2 Specialise → 3 Trade → 4 Review.
class _PhaseStepper extends StatelessWidget {
  const _PhaseStepper({required this.phase});

  final TradePhase phase;

  static const _steps = [TradePhase.autarky, TradePhase.specialise, TradePhase.trade, TradePhase.review];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Wrap(
      spacing: 4,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (i, step) in _steps.indexed) ...[
          if (i > 0) Icon(Icons.chevron_right, size: 18, color: scheme.outline),
          Builder(
            builder: (context) {
              final done = step.step < phase.step || phase == TradePhase.finished;
              final current = step == phase;
              return Semantics(
                label: 'Step ${step.step}, ${step.label}, ${done ? 'done' : (current ? 'now' : 'to come')}',
                excludeSemantics: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: current ? scheme.secondaryContainer : null,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: current ? scheme.secondary : scheme.outlineVariant),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 11,
                        backgroundColor: done || current ? scheme.secondary : scheme.surfaceContainerHighest,
                        child: done
                            ? Icon(Icons.check, size: 14, color: scheme.onSecondary)
                            : Text(
                                '${step.step}',
                                style: text.labelSmall?.copyWith(
                                  color: current ? scheme.onSecondary : scheme.onSurfaceVariant,
                                ),
                              ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          step.label,
                          style: text.labelLarge?.copyWith(fontWeight: current ? FontWeight.bold : null),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

/// One sentence saying what to do now (plus a hint on easier levels).
class _Instruction extends StatelessWidget {
  const _Instruction({required this.state});

  final TradeState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final r = s.rules;
    final cheapFish = r.a.opportunityCostOfFish <= r.b.opportunityCostOfFish ? r.a : r.b;
    final cheapCoconuts = cheapFish == r.a ? r.b : r.a;
    final (icon, sentence, hint) = switch (s.phase) {
      TradePhase.autarky => (
        Icons.person_outline,
        'No trading yet. Choose how many hours each island fishes; the rest go to coconuts. '
            'Each island eats only what it makes.',
        null,
      ),
      TradePhase.specialise => (
        Icons.tune,
        'Now change the hours so the islands make MORE in total, ready to trade.',
        r.showHints
            ? 'Hint: ${cheapFish.name} gives up the least to catch fish; '
                  '${cheapCoconuts.name} gives up the least to pick coconuts.'
            : null,
      ),
      TradePhase.trade => (
        Icons.sailing,
        'Choose how many fish ${s.a.name} sends and how many coconuts ${s.b.name} sends back.',
        s.tradeTries > 0
            ? 'That deal did not help both islands. ${s.triesLeft} ${s.triesLeft == 1 ? 'try' : 'tries'} left.'
            : null,
      ),
      TradePhase.review || TradePhase.finished => (
        Icons.fact_check_outlined,
        'Compare what each island has now with what it had alone, then see your results.',
        null,
      ),
    };
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(sentence, style: text.bodyLarge),
              if (hint != null) ...[
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lightbulb_outline, size: 18),
                    const SizedBox(width: 4),
                    Expanded(child: Text(hint, style: text.bodyMedium)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// "24 fish" with a fish icon, or "12 coconuts" with a palm icon.
class _Amount extends StatelessWidget {
  const _Amount({required this.icon, required this.text, this.style});

  final IconData icon;
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 20),
      const SizedBox(width: 4),
      Flexible(child: Text(text, style: style ?? Theme.of(context).textTheme.titleMedium)),
    ],
  );
}

/// A basket shown as two amounts with icons.
Widget _bundleRow(Bundle b, {TextStyle? style}) => Wrap(
  spacing: 16,
  runSpacing: 4,
  children: [
    _Amount(icon: _fishIcon, text: '${b.fish} fish', style: style),
    _Amount(icon: _coconutIcon, text: '${b.coconuts} coconuts', style: style),
  ],
);

/// An island's hours stepper with a live preview of what it will make.
class _IslandPlanCard extends StatelessWidget {
  const _IslandPlanCard({required this.island, required this.fishHours, required this.onChanged, this.alone});

  final Island island;
  final int fishHours;
  final ValueChanged<int> onChanged;

  /// What it had alone (shown in the Specialise phase for comparison).
  final Bundle? alone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final made = island.produce(fishHours);
    final oc = island.opportunityCostOfFish;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.landscape),
                const SizedBox(width: 8),
                Expanded(child: Text(island.name, style: text.titleMedium)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${island.fishPerHour} fish or ${island.coconutsPerHour} coconuts per hour · ${island.hours} hours a day',
              style: text.bodySmall,
            ),
            Text('1 fish costs ${formatAmount(oc)} ${oc <= 1 ? 'coconut' : 'coconuts'} here.', style: text.bodySmall),
            const SizedBox(height: 8),
            NumberStepper(
              icon: _fishIcon,
              label: 'Fishing hours',
              subtitle: '${island.hours - fishHours} hours left for coconuts',
              value: fishHours,
              max: island.hours,
              onChanged: onChanged,
            ),
            const SizedBox(height: 8),
            Text('Makes', style: text.labelLarge),
            _bundleRow(made),
            if (alone != null) ...[
              const SizedBox(height: 4),
              Text('Alone it made ${alone!.fish} fish and ${alone!.coconuts} coconuts.', style: text.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

/// The trade pickers plus the price (terms of trade).
class _TradeCard extends StatelessWidget {
  const _TradeCard({required this.state, required this.deal, required this.onFish, required this.onCoconuts});

  final TradeState state;
  final TradeDeal deal;
  final ValueChanged<int> onFish;
  final ValueChanged<int> onCoconuts;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final r = s.rules;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final terms = deal.termsOfTrade;
    final fair = deal.fishFromA > 0 && r.isFairPrice(terms);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.handshake_outlined),
                const SizedBox(width: 8),
                Expanded(child: Text('Make a deal', style: text.titleMedium)),
                Chip(
                  avatar: const Icon(Icons.replay, size: 18),
                  label: Text('${s.triesLeft} ${s.triesLeft == 1 ? 'try' : 'tries'} left'),
                ),
              ],
            ),
            Text(
              '${s.a.name} made ${s.prodA!.fish} fish and ${s.prodA!.coconuts} coconuts. '
              '${s.b.name} made ${s.prodB!.fish} fish and ${s.prodB!.coconuts} coconuts.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 8),
            NumberStepper(
              icon: _fishIcon,
              label: 'Fish ${s.a.name} sends',
              subtitle: 'to ${s.b.name} (max ${s.prodA!.fish})',
              value: deal.fishFromA,
              max: s.prodA!.fish,
              onChanged: onFish,
            ),
            const SizedBox(height: 8),
            NumberStepper(
              icon: _coconutIcon,
              label: 'Coconuts ${s.b.name} sends',
              subtitle: 'to ${s.a.name} (max ${s.prodB!.coconuts})',
              value: deal.coconutsFromB,
              max: s.prodB!.coconuts,
              onChanged: onCoconuts,
            ),
            const Divider(height: 24),
            Row(
              children: [
                const Icon(Icons.balance),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    deal.fishFromA == 0
                        ? 'Price: no fish traded yet'
                        : 'Price: 1 fish = ${formatAmount(terms)} coconuts',
                    style: text.titleSmall,
                  ),
                ),
              ],
            ),
            if (r.showHints) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    fair ? Icons.check_circle : Icons.info_outline,
                    size: 20,
                    color: fair ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Fair range: between ${formatAmount(r.lowTerms)} and ${formatAmount(r.highTerms)} '
                      'coconuts per fish (the two opportunity costs). '
                      '${fair ? 'This price is inside it.' : 'This price is not inside it.'}',
                      style: text.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Better off?" for one island: ✓ or ✗ with words, comparing with life alone.
class _BetterOffCard extends StatelessWidget {
  const _BetterOffCard({required this.island, required this.after, required this.alone, this.preview = false});

  final Island island;
  final Bundle after;
  final Bundle alone;

  /// True while the deal is still being planned ("would be" instead of "is").
  final bool preview;

  String _change(int now, int before, String good) {
    final diff = now - before;
    final sign = diff > 0 ? '+$diff' : '$diff';
    return '$now $good (alone $before, $sign)';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final better = after.dominates(alone);
    final color = better ? scheme.primary : scheme.error;
    final verdict = better
        ? (preview ? 'Would be better off' : 'Better off')
        : (preview ? 'Would NOT be better off' : 'Not better off');
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(better ? Icons.check_circle : Icons.cancel, color: color, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${island.name}: $verdict', style: text.titleSmall?.copyWith(color: color)),
                  const SizedBox(height: 4),
                  _Amount(icon: _fishIcon, text: _change(after.fish, alone.fish, 'fish'), style: text.bodyMedium),
                  _Amount(
                    icon: _coconutIcon,
                    text: _change(after.coconuts, alone.coconuts, 'coconuts'),
                    style: text.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Big win/lose message at the top of the Review step.
class _ReviewBanner extends StatelessWidget {
  const _ReviewBanner({required this.won});

  final bool won;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = won ? scheme.tertiaryContainer : scheme.errorContainer;
    final fg = won ? scheme.onTertiaryContainer : scheme.onErrorContainer;
    return Card(
      color: bg,
      child: ListTile(
        leading: Icon(won ? Icons.celebration : Icons.sentiment_dissatisfied, color: fg, size: 32),
        title: Text(
          won ? 'Both islands win from trade!' : 'Not everyone gained this time',
          style: TextStyle(color: fg, fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          won
              ? 'Look at the charts: the ✕ "After trade" dots sit outside what each island could make alone.'
              : 'A fair price is between the two opportunity costs, and each island should lean towards '
                    'what it gives up least to make.',
          style: TextStyle(color: fg),
        ),
      ),
    );
  }
}
