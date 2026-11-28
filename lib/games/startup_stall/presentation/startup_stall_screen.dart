import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../shared/application/game_controller.dart';
import '../../../shared/charts/econ_line_chart.dart';
import '../../../shared/widgets/game_scaffold.dart';
import '../../../shared/widgets/number_stepper.dart';
import '../../../shared/widgets/turn_result_sheet.dart';
import '../domain/day_conditions.dart';
import '../domain/stall_action.dart';
import '../domain/stall_state.dart';
import '../domain/startup_stall_game.dart';

/// An icon for each kind of weather (always shown next to its word).
IconData weatherIcon(Weather w) => switch (w) {
  Weather.sunny => Icons.wb_sunny,
  Weather.normal => Icons.cloud,
  Weather.rainy => Icons.umbrella,
};

/// Startup Stall play screen: read the forecast, pick a price and how many
/// cups to make, see a live preview, then open the stall for the day.
class StartupStallScreen extends ConsumerStatefulWidget {
  const StartupStallScreen({super.key});

  @override
  ConsumerState<StartupStallScreen> createState() => _StartupStallScreenState();
}

class _StartupStallScreenState extends ConsumerState<StartupStallScreen> {
  /// Today's plan. Null until the first build reads the starting values from the rules.
  /// Kept after each day as a starting point for the next.
  int? _price;
  int? _quantity;

  Future<void> _openStall(StallState s, DailyPlanAction plan) async {
    final day = s.day;
    final before = ref.read(gameControllerProvider)?.history.length;
    await ref.read(gameControllerProvider.notifier).submit(plan);
    final after = ref.read(gameControllerProvider);
    // Invalid move (snackbar already shown) or game over (Results takes over).
    if (!mounted || after == null || after.isOver || after.history.length == before) return;
    await showTurnResultSheet(context, after.lastResult!, title: 'Day $day results');
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(gameControllerProvider);
    if (controller == null || controller.current is! StallState) return const SizedBox.shrink();
    final s = controller.current as StallState;
    final r = s.rules;

    // The most cups you can pay for today; keep the plan inside the limits.
    final maxQty = StartupStallGame.maxAffordableQuantity(s);
    final price = (_price ?? r.startPrice).clamp(r.minPrice, r.maxPrice);
    final quantity = (_quantity ?? r.startQuantity).clamp(0, maxQty);
    final plan = DailyPlanAction(price: price.toDouble(), quantity: quantity);

    final history = controller.history.whereType<StallState>().toList();
    final cashSeries = const StartupStallGame().charts(history).where((c) => c.group == 'Cash by day').toList();

    return GameScaffold(
      title: 'Startup Stall',
      turnLabel: 'Day ${s.day} of ${r.days}',
      bottom: FilledButton.icon(
        onPressed: () => _openStall(s, plan),
        icon: const Icon(Icons.storefront),
        label: Text('Open the stall: $quantity cups at ${formatRupees(price.toDouble())}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _GoalBanner(state: s),
          const SizedBox(height: 12),
          _ForecastCard(state: s),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Today's plan", style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  NumberStepper(
                    icon: Icons.sell,
                    label: 'Price per cup (₹)',
                    subtitle: 'Higher price → more per cup, fewer customers',
                    value: price,
                    min: r.minPrice,
                    max: r.maxPrice,
                    onChanged: (v) => setState(() => _price = v),
                  ),
                  Slider(
                    value: price.toDouble(),
                    min: r.minPrice.toDouble(),
                    max: r.maxPrice.toDouble(),
                    divisions: r.maxPrice - r.minPrice,
                    label: formatRupees(price.toDouble()),
                    semanticFormatterCallback: (v) => 'Price ${formatRupees(v)}',
                    onChanged: (v) => setState(() => _price = v.round()),
                  ),
                  const Divider(height: 24),
                  NumberStepper(
                    icon: Icons.local_drink,
                    label: 'Cups to make',
                    subtitle: '${formatRupees(r.variableCostPerUnit)} of ingredients each · you can afford $maxQty',
                    value: quantity,
                    max: maxQty,
                    onChanged: (v) => setState(() => _quantity = v),
                  ),
                  if (maxQty > 0)
                    Slider(
                      value: quantity.toDouble(),
                      max: maxQty.toDouble(),
                      divisions: maxQty,
                      label: '$quantity cups',
                      semanticFormatterCallback: (v) => '${v.round()} cups',
                      onChanged: (v) => setState(() => _quantity = v.round()),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _PreviewCard(state: s, plan: plan),
          if (history.length > 1 && cashSeries.isNotEmpty) ...[
            const SizedBox(height: 24),
            EconLineChart(series: cashSeries, title: 'Your cash by day', height: 180),
          ],
        ],
      ),
    );
  }
}

/// The goal, your cash compared with the start, and a warning when cash is low.
class _GoalBanner extends StatelessWidget {
  const _GoalBanner({required this.state});

  final StallState state;

  @override
  Widget build(BuildContext context) {
    final r = state.rules;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final diff = state.totalProfit;
    final ahead = diff > 0;
    final danger = state.cash < r.dangerCash;
    final diffText = diff == 0
        ? 'level with your start'
        : '${formatRupees(diff.abs())} ${ahead ? 'ahead of' : 'behind'} your start';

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
                    'Goal: survive ${r.days} days and finish above ${formatRupees(r.startCash)}',
                    style: text.titleSmall?.copyWith(color: scheme.onPrimaryContainer),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.account_balance_wallet, color: scheme.onPrimaryContainer),
                    const SizedBox(width: 6),
                    Text(
                      'Cash ${formatRupees(state.cash)}',
                      style: text.headlineSmall?.copyWith(color: scheme.onPrimaryContainer),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      ahead ? Icons.trending_up : (diff == 0 ? Icons.trending_flat : Icons.trending_down),
                      color: scheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 4),
                    Text(diffText, style: text.bodyMedium?.copyWith(color: scheme.onPrimaryContainer)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Rent is ${formatRupees(r.fixedCostPerDay)} a day. If cash drops below that, the stall goes bankrupt.',
              style: text.bodySmall?.copyWith(color: scheme.onPrimaryContainer),
            ),
            if (danger) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber, color: scheme.onErrorContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Danger: cash is close to the rent. One bad day could make you bankrupt — '
                        'play it safe!',
                        style: TextStyle(color: scheme.onErrorContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Tomorrow's forecast (icon + word), how reliable it is, and exam day.
class _ForecastCard extends StatelessWidget {
  const _ForecastCard({required this.state});

  final StallState state;

  @override
  Widget build(BuildContext context) {
    final r = state.rules;
    final c = state.next;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final accuracy = (r.forecastAccuracy * 100).round();
    final pct = ((r.weatherMultiplier(c.forecast) - 1) * 100).round();
    final effect = pct == 0
        ? 'a normal crowd'
        : pct > 0
        ? 'about $pct% more customers'
        : 'about ${-pct}% fewer customers';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: scheme.tertiaryContainer,
                  child: Icon(weatherIcon(c.forecast), size: 32, color: scheme.onTertiaryContainer),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Today's forecast", style: text.labelLarge),
                      Text(c.forecast.label, style: text.headlineSmall),
                      Text('Usually means $effect', style: text.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              accuracy >= 100
                  ? 'The forecast is always right on this difficulty.'
                  : 'Forecasts are right about $accuracy% of the time — be ready for surprises.',
              style: text.bodySmall,
            ),
            if (c.examDay) ...[
              const SizedBox(height: 8),
              Chip(
                avatar: const Icon(Icons.school, size: 18),
                label: Text('Exam day: about ${((1 - r.examMultiplier) * 100).round()}% fewer customers'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Live numbers for the plan: ingredient cost, break-even and expected profit.
class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.state, required this.plan});

  final StallState state;
  final DailyPlanAction plan;

  @override
  Widget build(BuildContext context) {
    final r = state.rules;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final costs = StartupStallGame.costs(r);
    final ingredients = costs.ingredientCost(plan.quantity);
    final breakEven = costs.breakEvenQty(plan.price);
    final preview = StartupStallGame.previewIfForecastRight(state, plan);
    final profitable = preview.profit > 0;

    final breakEvenText = breakEven == null
        ? 'Never: at ${formatRupees(plan.price)} you earn nothing above the '
              '${formatRupees(r.variableCostPerUnit)} ingredients'
        : 'Sell $breakEven cups to pay the ${formatRupees(r.fixedCostPerDay)} rent'
              '${plan.quantity < breakEven ? ' (you are only making ${plan.quantity}!)' : ''}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text('Preview', style: text.titleMedium),
            ),
            ListTile(
              leading: const Icon(Icons.shopping_basket),
              title: Text('Ingredients cost ${formatRupees(ingredients)}'),
              subtitle: Text(
                '${plan.quantity} cups × ${formatRupees(r.variableCostPerUnit)} · paid now from your '
                '${formatRupees(state.cash)}',
              ),
            ),
            ListTile(
              leading: Icon(breakEven == null ? Icons.block : Icons.balance),
              title: const Text('Break-even'),
              subtitle: Text(breakEvenText),
            ),
            ListTile(
              leading: Icon(weatherIcon(state.next.forecast)),
              title: Text('If the forecast is right: about ${preview.customers} customers'),
              subtitle: Text(
                'You would sell ${preview.sold}'
                '${preview.unsold > 0 ? ' and waste ${preview.unsold}' : ''}'
                '${preview.missedCustomers > 0 ? ' and turn away ${preview.missedCustomers}' : ''}.',
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: profitable ? scheme.secondaryContainer : scheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      profitable ? Icons.thumb_up_alt_outlined : Icons.warning_amber,
                      color: profitable ? scheme.onSecondaryContainer : scheme.onErrorContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${profitable ? 'Expected profit' : 'Expected loss'}: '
                        '${formatRupees(preview.revenue)} revenue − ${formatRupees(preview.cost)} cost = '
                        '${preview.profit < 0 ? '−' : ''}${formatRupees(preview.profit.abs())}',
                        style: TextStyle(
                          color: profitable ? scheme.onSecondaryContainer : scheme.onErrorContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
