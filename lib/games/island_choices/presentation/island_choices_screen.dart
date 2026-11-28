import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/application/game_controller.dart';
import '../../../shared/charts/econ_line_chart.dart';
import '../../../shared/widgets/game_scaffold.dart';
import '../../../shared/widgets/number_stepper.dart';
import '../../../shared/widgets/turn_result_sheet.dart';
import '../domain/activity.dart';
import '../domain/island_action.dart';
import '../domain/island_choices_game.dart';
import '../domain/island_state.dart';

IconData activityIcon(Activity a) => switch (a) {
  Activity.fish => Icons.set_meal,
  Activity.collectWater => Icons.water_drop,
  Activity.gatherWood => Icons.forest,
  Activity.build => Icons.cottage,
};

/// Island Choices play screen: see your supplies, split your hours, end the day.
class IslandChoicesScreen extends ConsumerStatefulWidget {
  const IslandChoicesScreen({super.key});

  @override
  ConsumerState<IslandChoicesScreen> createState() => _IslandChoicesScreenState();
}

class _IslandChoicesScreenState extends ConsumerState<IslandChoicesScreen> {
  /// The plan being made for today. Kept after each day as a starting point.
  final Map<Activity, int> _hours = {for (final a in Activity.values) a: 0};

  int _used() => _hours.values.fold(0, (a, b) => a + b);

  void _set(IslandState s, Activity a, int value) {
    setState(() {
      _hours[a] = value;
      // Less wood gathered can mean less building is possible.
      final maxBuild = IslandChoicesGame.maxBuildHours(s, _hours[Activity.gatherWood]!);
      if (_hours[Activity.build]! > maxBuild) _hours[Activity.build] = maxBuild;
    });
  }

  Future<void> _endDay(IslandState s) async {
    final day = s.day;
    final before = ref.read(gameControllerProvider)?.history.length;
    await ref.read(gameControllerProvider.notifier).submit(AllocateHoursAction(Map.of(_hours)));
    final after = ref.read(gameControllerProvider);
    // Invalid move (snackbar already shown) or game over (Results takes over).
    if (!mounted || after == null || after.isOver || after.history.length == before) return;
    await showTurnResultSheet(context, after.lastResult!, title: 'End of day $day', noEventsText: 'A quiet night');
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(gameControllerProvider);
    if (controller == null || controller.current is! IslandState) return const SizedBox.shrink();
    final s = controller.current as IslandState;
    final r = s.rules;
    final left = r.hoursPerDay - _used();
    final text = Theme.of(context).textTheme;

    // Preview of tonight (before any luck): produce, build, then eat and drink.
    final preview = IslandChoicesGame.produceAndBuild(s, AllocateHoursAction(_hours));
    final foodTonight = preview.food - r.needFood;
    final waterTonight = preview.water - r.needWater;
    final maxBuild = IslandChoicesGame.maxBuildHours(s, _hours[Activity.gatherWood]!);

    final history = controller.history.whereType<IslandState>().toList();
    final supplies = const IslandChoicesGame().charts(history).where((c) => c.id == 'food' || c.id == 'water').toList();

    return GameScaffold(
      title: 'Island Choices',
      turnLabel: 'Day ${s.day} of ${r.days}',
      bottom: FilledButton.icon(
        onPressed: left == 0 ? () => _endDay(s) : null,
        icon: const Icon(Icons.nights_stay),
        label: Text(left == 0 ? 'End day' : '$left hours left to plan'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _GoalBanner(day: s.day, days: r.days, danger: s.food < r.needFood || s.water < r.needWater),
          const SizedBox(height: 12),
          Row(
            children: [
              _Supply(icon: Icons.set_meal, label: 'Food', value: s.food, need: r.needFood),
              const SizedBox(width: 8),
              _Supply(icon: Icons.water_drop, label: 'Water', value: s.water, need: r.needWater),
              const SizedBox(width: 8),
              _Supply(icon: Icons.forest, label: 'Wood', value: s.wood),
              const SizedBox(width: 8),
              _Supply(
                icon: Icons.cottage,
                label: 'Shelter',
                value: s.shelter,
                note: s.shelter >= r.safeShelter ? 'storm-safe' : 'safe at ${r.safeShelter}',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Plan your ${r.hoursPerDay} hours', style: text.titleMedium)),
                      Chip(avatar: const Icon(Icons.schedule, size: 18), label: Text('$left left')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final a in Activity.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: NumberStepper(
                        icon: activityIcon(a),
                        label: a.label,
                        subtitle: a == Activity.build
                            ? '+${r.buildRate} shelter/hour, uses ${r.buildWoodCost} wood (max $maxBuild today)'
                            : '+${r.ratePerHour(a)} ${a.produces} per hour',
                        value: _hours[a]!,
                        max: a == Activity.build ? (_hours[a]! + left).clamp(0, maxBuild) : _hours[a]! + left,
                        onChanged: (v) => _set(s, a, v),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _TonightPreview(food: foodTonight, water: waterTonight, needFood: r.needFood, needWater: r.needWater),
          if (supplies.isNotEmpty && history.length > 1) ...[
            const SizedBox(height: 24),
            EconLineChart(series: supplies, title: 'Your supplies by day', height: 160),
          ],
        ],
      ),
    );
  }
}

/// Always shows how to win and lose: a row of days (✓ survived, ★ today,
/// ○ still to come) and the lose rule, in red when supplies are low.
class _GoalBanner extends StatelessWidget {
  const _GoalBanner({required this.day, required this.days, required this.danger});

  final int day;
  final int days;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final fg = danger ? scheme.onErrorContainer : scheme.onTertiaryContainer;
    return Card(
      color: danger ? scheme.errorContainer : scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.flag, color: fg),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Goal: survive $days days until the rescue ship arrives',
                    style: text.titleSmall?.copyWith(color: fg),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              label: 'Day $day of $days. ${day - 1} days survived.',
              child: Row(
                children: [
                  for (var d = 1; d <= days; d++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 400),
                          height: 28,
                          decoration: BoxDecoration(
                            color: d < day ? scheme.primary : (d == day ? scheme.tertiary : fg.withValues(alpha: 0.15)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            d < day ? Icons.check : (d == day ? Icons.star : (d == days ? Icons.sailing : null)),
                            size: 16,
                            color: d < day ? scheme.onPrimary : (d == day ? scheme.onTertiary : fg),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(danger ? Icons.warning_amber : Icons.info_outline, size: 18, color: fg),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    danger
                        ? 'Danger: you don\'t have enough for tonight yet. If food or water drops below 0, you lose!'
                        : 'You lose if food or water ever drops below 0.',
                    style: text.bodySmall?.copyWith(color: fg),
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

/// One supply tile: icon, amount and a hint.
class _Supply extends StatelessWidget {
  const _Supply({required this.icon, required this.label, required this.value, this.need, this.note});

  final IconData icon;
  final String label;
  final int value;
  final int? need;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hint = note ?? (need != null ? 'need $need' : '');
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            children: [
              Icon(icon),
              const SizedBox(height: 4),
              Text('$value', style: text.titleLarge),
              Text(label, style: text.labelSmall),
              if (hint.isNotEmpty) Text(hint, style: text.labelSmall, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

/// "After dinner tonight you'll have …", warning if the plan runs out.
class _TonightPreview extends StatelessWidget {
  const _TonightPreview({required this.food, required this.water, required this.needFood, required this.needWater});

  final int food;
  final int water;
  final int needFood;
  final int needWater;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final danger = food < 0 || water < 0;
    return Card(
      color: danger ? scheme.errorContainer : scheme.secondaryContainer,
      child: ListTile(
        leading: Icon(
          danger ? Icons.warning_amber : Icons.restaurant,
          color: danger ? scheme.onErrorContainer : scheme.onSecondaryContainer,
        ),
        title: Text(
          danger ? 'This plan runs out tonight!' : 'After eating $needFood food and drinking $needWater water',
          style: TextStyle(color: danger ? scheme.onErrorContainer : scheme.onSecondaryContainer),
        ),
        subtitle: Text(
          'You will have $food food and $water water left (if the night is quiet).',
          style: TextStyle(color: danger ? scheme.onErrorContainer : scheme.onSecondaryContainer),
        ),
      ),
    );
  }
}
