import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../shared/application/game_controller.dart';
import '../../../shared/charts/econ_line_chart.dart';
import '../../../shared/widgets/game_scaffold.dart';
import '../../../shared/widgets/turn_result_sheet.dart';
import '../domain/central_bank_action.dart';
import '../domain/central_bank_game.dart';
import '../domain/economy_params.dart';
import '../domain/economy_state.dart';

/// An interest rate with two decimals, e.g. "6.25%" (rates move in 0.25 steps,
/// so one decimal would show 6.25 as a confusing "6.3%").
String formatRate(double v) => '${v.toStringAsFixed(2)}%';

/// Central Bank Challenge play screen: a dashboard of the economy, the
/// interest-rate decision, and a chart of inflation against the target band.
class CentralBankScreen extends ConsumerStatefulWidget {
  const CentralBankScreen({super.key});

  @override
  ConsumerState<CentralBankScreen> createState() => _CentralBankScreenState();
}

class _CentralBankScreenState extends ConsumerState<CentralBankScreen> {
  /// The rate being chosen. null = not touched yet, so start from the current rate.
  double? _rate;

  Future<void> _playQuarter(EconomyState s, double rate) async {
    final quarter = s.currentQuarter;
    final before = ref.read(gameControllerProvider)?.history.length;
    await ref.read(gameControllerProvider.notifier).submit(SetRateAction(rate));
    final after = ref.read(gameControllerProvider);
    // Invalid move (snackbar already shown) or game over (Results takes over).
    if (!mounted || after == null || after.isOver || after.history.length == before) return;
    await showTurnResultSheet(
      context,
      after.lastResult!,
      title: 'Quarter $quarter report',
      noEventsText: 'A calm quarter — no shocks',
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(gameControllerProvider);
    if (controller == null || controller.current is! EconomyState) return const SizedBox.shrink();
    final s = controller.current as EconomyState;
    final p = s.params;
    final rate = (_rate ?? s.policyRate).clamp(p.minRate, p.maxRate).toDouble();

    final history = controller.history.whereType<EconomyState>().toList();
    final chartSeries = const CentralBankGame()
        .charts(history)
        .where((c) => c.group == 'Inflation (%)' || c.id == 'rate')
        .toList();

    return GameScaffold(
      title: 'Central Bank',
      turnLabel: 'Q${s.currentQuarter} of ${p.quarters}',
      bottom: FilledButton.icon(
        onPressed: () => _playQuarter(s, rate),
        icon: const Icon(Icons.gavel),
        label: Text('Set ${formatRate(rate)} & play quarter'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _GoalBanner(state: s),
          const SizedBox(height: 12),
          _Dashboard(state: s),
          const SizedBox(height: 12),
          _RatePicker(state: s, rate: rate, onChanged: (v) => setState(() => _rate = v)),
          const SizedBox(height: 12),
          const _ThermostatTip(),
          const SizedBox(height: 24),
          if (history.length > 1)
            EconLineChart(series: chartSeries, title: 'Inflation vs. your interest rate', height: 200)
          else
            Card(
              child: ListTile(
                leading: const Icon(Icons.show_chart),
                title: const Text('Your chart appears after the first quarter'),
                subtitle: Text(
                  'It will show inflation, the ${_n(p.bandLow)}–${_n(p.bandHigh)}% target band and your rate.',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A plain number without a needless ".0", e.g. 12.0 → "12".
String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

/// The goal, the crisis limits, and a loud warning when close to a crisis.
class _GoalBanner extends StatelessWidget {
  const _GoalBanner({required this.state});

  final EconomyState state;

  @override
  Widget build(BuildContext context) {
    final p = state.params;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final danger = CentralBankGame.nearCrisis(state);
    final jobsBroken = CentralBankGame.peakUnemployment(state) > p.maxUnemployment;
    final bg = danger ? scheme.errorContainer : scheme.primaryContainer;
    final fg = danger ? scheme.onErrorContainer : scheme.onPrimaryContainer;

    return Card(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(danger ? Icons.warning_amber : Icons.flag, color: fg),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    danger ? 'Danger: close to a crisis!' : 'Your goal',
                    style: text.titleMedium?.copyWith(color: fg),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Keep inflation ${_n(p.bandLow)}–${_n(p.bandHigh)}% for the last ${p.winQuarters} quarters, '
              'and never let unemployment pass ${_n(p.maxUnemployment)}%.',
              style: text.bodyMedium?.copyWith(color: fg),
            ),
            const SizedBox(height: 4),
            Text(
              'Crisis (game over at once): inflation above ${_n(p.crisisInflation)}% '
              'or unemployment above ${_n(p.crisisUnemployment)}%.',
              style: text.bodySmall?.copyWith(color: fg),
            ),
            if (jobsBroken) ...[
              const SizedBox(height: 8),
              Text(
                'Unemployment already passed ${_n(p.maxUnemployment)}%, so you can\'t win this one — '
                'play on for the best score!',
                style: text.bodySmall?.copyWith(color: fg, fontWeight: FontWeight.w600),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Four big tiles: inflation, unemployment, growth and the current rate.
class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.state});

  final EconomyState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final p = s.params;
    final inflation = _inflationStatus(s.inflation, p);
    final jobs = _jobsStatus(s.unemployment, p);
    final growth = _growthStatus(s.outputGap);
    final real = s.realRate;

    final tiles = [
      _Tile(
        icon: Icons.local_fire_department,
        label: 'Inflation',
        value: formatPercent(s.inflation),
        status: inflation,
      ),
      _Tile(icon: Icons.work_outline, label: 'Unemployment', value: formatPercent(s.unemployment), status: jobs),
      _Tile(icon: Icons.trending_up, label: 'Growth', value: formatPercent(s.growth), status: growth),
      _Tile(
        icon: Icons.account_balance,
        label: 'Interest rate',
        value: formatRate(s.policyRate),
        status: _Status(
          Icons.info_outline,
          'Real rate now ${formatPercent(real)} (neutral ${formatPercent(p.neutralRealRate)})',
          _Level.neutral,
        ),
      ),
    ];

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: tiles[0]),
              const SizedBox(width: 8),
              Expanded(child: tiles[1]),
            ],
          ),
        ),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: tiles[2]),
              const SizedBox(width: 8),
              Expanded(child: tiles[3]),
            ],
          ),
        ),
      ],
    );
  }

  static _Status _inflationStatus(double pi, EconomyParams p) {
    if (pi > p.crisisInflation) return const _Status(Icons.dangerous, 'Crisis!', _Level.bad);
    if (pi >= p.warnInflation) return const _Status(Icons.warning_amber, 'Near crisis', _Level.bad);
    if (pi > p.bandHigh) return const _Status(Icons.arrow_upward, 'Above target band', _Level.warn);
    if (pi < p.bandLow) return const _Status(Icons.arrow_downward, 'Below target band', _Level.warn);
    return const _Status(Icons.check_circle_outline, 'In target band', _Level.good);
  }

  static _Status _jobsStatus(double u, EconomyParams p) {
    if (u > p.maxUnemployment) return const _Status(Icons.dangerous, 'Too high', _Level.bad);
    if (u >= p.warnUnemployment) return const _Status(Icons.warning_amber, 'Near the limit', _Level.bad);
    if (u > p.unemploymentPenaltyFrom) return const _Status(Icons.arrow_upward, 'High (costs points)', _Level.warn);
    return const _Status(Icons.check_circle_outline, 'OK', _Level.good);
  }

  /// Growth is described by the output gap: how far from normal speed the economy is.
  static _Status _growthStatus(double gap) {
    if (gap > 1) return const _Status(Icons.whatshot, 'Running hot', _Level.warn);
    if (gap < -1) return const _Status(Icons.ac_unit, 'Slowing down', _Level.warn);
    return const _Status(Icons.check_circle_outline, 'Normal speed', _Level.good);
  }
}

enum _Level { good, warn, bad, neutral }

/// A status line: always an icon AND words, so colour is never the only signal.
class _Status {
  const _Status(this.icon, this.text, this.level);
  final IconData icon;
  final String text;
  final _Level level;
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.label, required this.value, required this.status});

  final IconData icon;
  final String label;
  final String value;
  final _Status status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final statusColor = switch (status.level) {
      _Level.good => AppTheme.win,
      _Level.warn => scheme.tertiary,
      _Level.bad => scheme.error,
      _Level.neutral => scheme.onSurfaceVariant,
    };
    return Semantics(
      label: '$label $value, ${status.text}',
      excludeSemantics: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 20, color: scheme.primary),
                  const SizedBox(width: 6),
                  Expanded(child: Text(label, style: text.labelLarge)),
                ],
              ),
              const SizedBox(height: 4),
              Text(value, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(status.icon, size: 16, color: statusColor),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(status.text, style: text.bodySmall?.copyWith(color: statusColor)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The decision: a slider in 0.25 steps plus − / + buttons, showing
/// "Raise / Hold / Cut" and the real rate it will create next quarter.
class _RatePicker extends StatelessWidget {
  const _RatePicker({required this.state, required this.rate, required this.onChanged});

  final EconomyState state;
  final double rate;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = state.params;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final change = rate - state.policyRate;
    final divisions = ((p.maxRate - p.minRate) / p.rateStep).round();

    // Round to a whole number of steps so 0.1-style floating-point errors never creep in.
    double snap(double v) =>
        (p.minRate + ((v - p.minRate) / p.rateStep).round() * p.rateStep).clamp(p.minRate, p.maxRate).toDouble();

    final (IconData changeIcon, String changeText) = change.abs() < 1e-9
        ? (Icons.trending_flat, 'Hold at ${formatRate(rate)}')
        : change > 0
        ? (Icons.trending_up, 'Raise by ${formatRate(change)}')
        : (Icons.trending_down, 'Cut by ${formatRate(-change)}');

    final realNext = CentralBankGame.previewRealRate(state, rate);
    final effect = realNext > p.neutralRealRate + 0.25
        ? 'above neutral → will cool the economy and slow inflation'
        : realNext < p.neutralRealRate - 0.25
        ? 'below neutral → will heat the economy and push inflation up'
        : 'about neutral → will barely push the economy';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your interest rate decision', style: text.titleMedium),
            const SizedBox(height: 8),
            // Wrap (not Row) so the chip drops below the number with a large font.
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  formatRate(rate),
                  style: text.displaySmall?.copyWith(fontWeight: FontWeight.w700, color: scheme.primary),
                ),
                Chip(avatar: Icon(changeIcon, size: 18), label: Text(changeText)),
              ],
            ),
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: 'Lower the rate by ${_n(p.rateStep)}',
                  onPressed: rate > p.minRate ? () => onChanged(snap(rate - p.rateStep)) : null,
                  icon: const Icon(Icons.remove),
                ),
                Expanded(
                  child: Slider(
                    value: rate,
                    min: p.minRate,
                    max: p.maxRate,
                    divisions: divisions,
                    label: formatRate(rate),
                    semanticFormatterCallback: formatRate,
                    onChanged: (v) => onChanged(snap(v)),
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Raise the rate by ${_n(p.rateStep)}',
                  onPressed: rate < p.maxRate ? () => onChanged(snap(rate + p.rateStep)) : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.schedule, size: 18, color: scheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Starts working next quarter. Real rate then ≈ ${formatRate(rate)} − '
                    '${formatPercent(CentralBankGame.expectedNextInflation(state))} expected inflation = '
                    '${formatPercent(realNext)}: $effect.',
                    style: text.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The big idea of this game in two sentences.
class _ThermostatTip extends StatelessWidget {
  const _ThermostatTip();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.tertiaryContainer,
      child: ListTile(
        leading: Icon(Icons.thermostat, color: scheme.onTertiaryContainer),
        title: Text('Tip: a thermostat with a delay', style: TextStyle(color: scheme.onTertiaryContainer)),
        subtitle: Text(
          'Like heating a slow room, your rate works one quarter late. If you yank it hard every '
          'time, inflation overshoots and swings back and forth. Small, steady steps win.',
          style: TextStyle(color: scheme.onTertiaryContainer),
        ),
      ),
    );
  }
}
