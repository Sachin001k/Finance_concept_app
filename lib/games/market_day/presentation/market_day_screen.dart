import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../shared/application/game_controller.dart';
import '../../../shared/charts/econ_line_chart.dart';
import '../../../shared/charts/supply_demand_chart.dart';
import '../../../shared/widgets/game_scaffold.dart';
import '../../../shared/widgets/number_stepper.dart';
import '../../../shared/widgets/turn_result_sheet.dart';
import '../domain/market_action.dart';
import '../domain/market_curves.dart';
import '../domain/market_day_game.dart';
import '../domain/market_state.dart';

/// Turns the game's market numbers into the chart's line shapes.
StraightLine _demandLine(MarketCurves m) => StraightLine(m.demandA, -m.demandB);
StraightLine _supplyLine(MarketCurves m) => StraightLine(m.supplyC, m.supplyD);

String _kg(double q) => '${q.round()} kg';

/// Market Day play screen: read the news, look at the market, pick a price,
/// open the market.
class MarketDayScreen extends ConsumerStatefulWidget {
  const MarketDayScreen({super.key});

  @override
  ConsumerState<MarketDayScreen> createState() => _MarketDayScreenState();
}

class _MarketDayScreenState extends ConsumerState<MarketDayScreen> {
  /// The price being chosen. Starts at the config's startPrice and then
  /// remembers the last price played.
  int? _price;

  Future<void> _openMarket(MarketState s, int price) async {
    final round = s.round;
    final before = ref.read(gameControllerProvider)?.history.length;
    await ref.read(gameControllerProvider.notifier).submit(SetPriceAction(price));
    final after = ref.read(gameControllerProvider);
    // Invalid move (snackbar already shown) or game over (Results takes over).
    if (!mounted || after == null || after.isOver || after.history.length == before) return;
    await showTurnResultSheet(
      context,
      after.lastResult!,
      title: 'Round $round results',
      noEventsText: 'No news this round',
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(gameControllerProvider);
    if (controller == null || controller.current is! MarketState) return const SizedBox.shrink();
    final s = controller.current as MarketState;
    final r = s.rules;
    final price = (_price ?? (s.results.isEmpty ? r.startPrice : s.results.last.price)).clamp(r.minPrice, r.maxPrice);

    // What would happen at this price (only shown if the difficulty allows).
    final preview = MarketDayGame.playRound(s, price);
    final last = s.results.isEmpty ? null : s.results.last;

    // On Hard the equilibrium stays hidden until after a round: then we show
    // the one from the round just played.
    final double? dotPrice = r.showCurves ? s.market.equilibriumPrice : last?.equilibriumPrice;
    final double? dotQuantity = r.showCurves ? s.market.equilibriumQuantity : last?.equilibriumQuantity;

    final history = controller.history.whereType<MarketState>().toList();
    final priceChart = const MarketDayGame()
        .charts(history)
        .where((c) => c.group == 'Your price vs equilibrium price')
        .toList();

    return GameScaffold(
      title: 'Market Day',
      turnLabel: 'Round ${s.round} of ${r.rounds}',
      bottom: FilledButton.icon(
        onPressed: () => _openMarket(s, price),
        icon: const Icon(Icons.storefront),
        label: Text('Open the market at ${formatRupees(price.toDouble())}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _GoalBanner(state: s),
          if (s.newShock != null) ...[const SizedBox(height: 12), _NewsCard(state: s)],
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Text('The fruit market today', style: Theme.of(context).textTheme.titleMedium),
                  ),
                  SupplyDemandChart(
                    demand: _demandLine(s.market),
                    supply: _supplyLine(s.market),
                    oldDemand: s.previousMarket == null ? null : _demandLine(s.previousMarket!),
                    oldSupply: s.previousMarket == null ? null : _supplyLine(s.previousMarket!),
                    minPrice: 0,
                    maxPrice: r.maxPrice.toDouble(),
                    playerPrice: price.toDouble(),
                    equilibriumPrice: dotPrice,
                    equilibriumQuantity: dotQuantity,
                    equilibriumLabel: r.showCurves ? 'Equilibrium' : "Last round's equilibrium",
                    showGap: r.showPreview,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _PricePicker(price: price, min: r.minPrice, max: r.maxPrice, onChanged: (v) => setState(() => _price = v)),
          const SizedBox(height: 12),
          if (r.showPreview)
            _PreviewCard(result: preview)
          else
            const Card(
              child: ListTile(
                leading: Icon(Icons.visibility_off_outlined),
                title: Text('Hard mode: no preview'),
                subtitle: Text('Read where the lines cross and trust your judgement!'),
              ),
            ),
          if (last != null) ...[const SizedBox(height: 12), _LastRoundCard(result: last)],
          if (history.length > 2 && priceChart.isNotEmpty) ...[
            const SizedBox(height: 24),
            EconLineChart(series: priceChart, title: 'Your price vs equilibrium price', height: 160),
          ],
        ],
      ),
    );
  }
}

/// Always-visible goal: "Average balance ≥ 80 to win", how you're doing and
/// what you still need.
class _GoalBanner extends StatelessWidget {
  const _GoalBanner({required this.state});

  final MarketState state;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final r = state.rules;
    final target = r.winAvgBalance;
    final played = state.results.length;
    final left = r.rounds - played;
    final avg = state.averageBalance;

    // What each remaining round must score, on average, to still reach the target:
    // (target × all rounds − points so far) ÷ rounds left.
    final pointsSoFar = avg * played;
    final neededPerRound = left > 0 ? (target * r.rounds - pointsSoFar) / left : 0.0;

    final (IconData icon, String status) = switch (played) {
      0 => (Icons.flag_outlined, 'Balance = how well buyers and sellers match. 100 is perfect.'),
      _ when neededPerRound <= 0 => (Icons.emoji_events, 'Win locked in! Keep going for a top score.'),
      _ when state.bestPossibleAverage < target => (
        Icons.sentiment_dissatisfied_outlined,
        'A win is out of reach now — aim for the best score you can.',
      ),
      _ when avg >= target => (
        Icons.emoji_events_outlined,
        'On track to win! Score ${neededPerRound.toStringAsFixed(0)}+ per round to stay there.',
      ),
      _ => (Icons.trending_up, 'Score ${neededPerRound.toStringAsFixed(0)}+ in each of the last $left rounds to win.'),
    };

    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.flag, color: scheme.onPrimaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Goal: average balance ≥ ${target.toStringAsFixed(0)} to win',
                    style: text.titleMedium?.copyWith(color: scheme.onPrimaryContainer),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              played == 0 ? 'Average so far: — (no rounds yet)' : 'Average so far: ${avg.toStringAsFixed(1)} of 100',
              style: text.bodyLarge?.copyWith(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            _ProgressWithTarget(value: avg / 100, target: target / 100),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: scheme.onPrimaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(status, style: text.bodyMedium?.copyWith(color: scheme.onPrimaryContainer)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A progress bar with a little flag line marking the win target.
class _ProgressWithTarget extends StatelessWidget {
  const _ProgressWithTarget({required this.value, required this.target});

  final double value;
  final double target;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Average ${(value * 100).toStringAsFixed(1)} of 100, target ${(target * 100).toStringAsFixed(0)}',
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          clipBehavior: Clip.none,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: value.clamp(0.0, 1.0),
                minHeight: 12,
                backgroundColor: scheme.surface,
              ),
            ),
            Positioned(
              left: (box.maxWidth * target.clamp(0.0, 1.0)) - 1.5,
              top: -4,
              child: Container(width: 3, height: 20, color: scheme.onPrimaryContainer),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Breaking news!" — the shock that hit at the start of this round.
class _NewsCard extends StatelessWidget {
  const _NewsCard({required this.state});

  final MarketState state;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final shock = state.newShock!;
    final old = state.previousMarket!.equilibriumPrice;
    final now = state.market.equilibriumPrice;
    final line = shock.movesDemand ? 'Demand (buyers)' : 'Supply (sellers)';
    final grows = shock.movesDemand ? shock.demandA >= 0 : shock.supplyC >= 0;
    final onColor = scheme.onTertiaryContainer;

    return Card(
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.campaign, color: onColor),
                const SizedBox(width: 8),
                Text('Breaking news!', style: text.labelLarge?.copyWith(color: onColor)),
              ],
            ),
            const SizedBox(height: 8),
            Text(shock.title, style: text.titleLarge?.copyWith(color: onColor)),
            const SizedBox(height: 4),
            Text(shock.description, style: text.bodyMedium?.copyWith(color: onColor)),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(grows ? Icons.arrow_forward : Icons.arrow_back, color: onColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    state.rules.showCurves
                        ? '$line moved ${grows ? 'right' : 'left'}: equilibrium price '
                              '${formatRupees(old)} → ${formatRupees(now)}'
                        : '$line moved ${grows ? 'right' : 'left'}. Where is the equilibrium now?',
                    style: text.bodyMedium?.copyWith(color: onColor, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            if (state.shocksSoFar.length > 1) ...[
              const SizedBox(height: 8),
              Text(
                'Still in effect: ${state.shocksSoFar.where((x) => x.id != shock.id).map((x) => x.title).join(', ')}',
                style: text.bodySmall?.copyWith(color: onColor),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Big price display, a slider for quick moves and − / + for fine tuning.
class _PricePicker extends StatelessWidget {
  const _PricePicker({required this.price, required this.min, required this.max, required this.onChanged});

  final int price;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NumberStepper(
              icon: Icons.sell,
              label: 'Your price',
              subtitle: '₹ per kilo of fruit',
              value: price,
              min: min,
              max: max,
              onChanged: onChanged,
            ),
            Slider(
              value: price.toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: max > min ? max - min : null,
              label: formatRupees(price.toDouble()),
              semanticFormatterCallback: (v) => 'Price ${formatRupees(v)}',
              onChanged: (v) => onChanged(v.round()),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${formatRupees(min.toDouble())} cheap', style: text.labelSmall),
                  Text('${formatRupees(max.toDouble())} dear', style: text.labelSmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Live preview: buyers, sellers, sales and the shortage/surplus at this price.
class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.result});

  final RoundResult result;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final x = result;
    final balanced = x.shortage < 0.5 && x.surplus < 0.5;

    final (IconData icon, String title, String hint, Color bg, Color fg) = balanced
        ? (
            Icons.check_circle,
            'Balanced! Buyers and sellers match.',
            'This is the equilibrium price.',
            scheme.secondaryContainer,
            scheme.onSecondaryContainer,
          )
        : x.shortage > 0
        ? (
            Icons.remove_shopping_cart_outlined,
            'Shortage: ${_kg(x.shortage)}',
            'Buyers go home empty-handed. A higher price would help.',
            scheme.errorContainer,
            scheme.onErrorContainer,
          )
        : (
            Icons.inventory_2_outlined,
            'Surplus: ${_kg(x.surplus)} unsold',
            'Sellers brought too much. A lower price would help.',
            scheme.errorContainer,
            scheme.onErrorContainer,
          );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('At ${formatRupees(x.price.toDouble())} …', style: text.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Stat(icon: Icons.groups, label: 'Buyers want', value: _kg(x.quantityDemanded)),
                _Stat(icon: Icons.agriculture, label: 'Sellers bring', value: _kg(x.quantitySupplied)),
                _Stat(icon: Icons.shopping_basket, label: 'Sold', value: _kg(x.traded)),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: fg),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: text.titleSmall?.copyWith(color: fg)),
                        Text(hint, style: text.bodySmall?.copyWith(color: fg)),
                        const SizedBox(height: 4),
                        Text(
                          'Balance score: ${x.balance.toStringAsFixed(1)}',
                          style: text.labelLarge?.copyWith(color: fg),
                        ),
                      ],
                    ),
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

/// A small tile: icon, label and number.
class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 96),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20),
          Text(value, style: text.titleMedium),
          Text(label, style: text.labelSmall),
        ],
      ),
    );
  }
}

/// What happened last round, with the equilibrium revealed.
class _LastRoundCard extends StatelessWidget {
  const _LastRoundCard({required this.result});

  final RoundResult result;

  @override
  Widget build(BuildContext context) {
    final x = result;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.history),
        title: Text('Last round (${x.round}): balance ${x.balance.toStringAsFixed(1)}'),
        subtitle: Text(
          'You charged ${formatRupees(x.price.toDouble())}. '
          'The equilibrium was ${formatRupees(x.equilibriumPrice)} (${_kg(x.equilibriumQuantity)}).',
        ),
      ),
    );
  }
}
