import 'dart:math' as math;

import '../../../core/engine/chart_series.dart';
import '../../../core/engine/econ_game.dart';
import '../../../core/engine/game_config.dart';
import '../../../core/engine/game_info.dart';
import '../../../core/engine/game_outcome.dart';
import '../../../core/engine/insight.dart';
import '../../../core/engine/play_review.dart';
import '../../../core/engine/turn_result.dart';
import '../../../core/engine/validation_result.dart';
import '../../../core/events/event_deck.dart';
import '../../../core/events/game_event.dart';
import '../../../core/random/random_source.dart';
import 'activity.dart';
import 'island_action.dart';
import 'island_rules.dart';
import 'island_state.dart';
import 'opportunity_cost.dart';
import 'island_review.dart';

/// Game 1 — Island Choices: survive 7 days with only 10 hours a day.
///
/// Teaches **scarcity** (you can't do everything) and **opportunity cost**
/// (every choice has a hidden price: the next best thing you gave up).
class IslandChoicesGame extends EconGame<IslandState, IslandAction> {
  const IslandChoicesGame();

  static const String id = 'island_choices';

  static const _costs = OpportunityCostCalculator();

  @override
  GameInfo get info => const GameInfo(
    id: id,
    title: 'Island Choices',
    pitch: 'Shipwrecked with only 10 hours a day. What will you give up?',
    econConcept: 'Scarcity & opportunity cost',
    mathConcept: 'Arithmetic & trade-offs',
    engConcept: 'Allocating limited resources',
    difficulty: 1,
    iconName: 'island',
  );

  @override
  IslandState initialState(GameConfig config, RandomSource rng) {
    final rules = IslandRules.fromConfig(config);
    return IslandState(
      rules: rules,
      day: 1,
      food: rules.startFood,
      water: rules.startWater,
      wood: rules.startWood,
      shelter: rules.startShelter,
    );
  }

  /// The most hours you can build today: wood you have plus wood you gather
  /// today, divided by the wood each hour of building uses (rounded down).
  static int maxBuildHours(IslandState s, int gatherWoodHours) =>
      (s.wood + s.rules.woodRate * gatherWoodHours) ~/ s.rules.buildWoodCost;

  @override
  ValidationResult validate(IslandState state, IslandAction action) {
    switch (action) {
      case AllocateHoursAction():
        final r = state.rules;
        if (Activity.values.any((a) => action.of(a) < 0)) {
          return const ValidationResult.invalid('Hours cannot be negative.');
        }
        if (action.total != r.hoursPerDay) {
          return ValidationResult.invalid('Use exactly ${r.hoursPerDay} hours (you planned ${action.total}).');
        }
        final maxBuild = maxBuildHours(state, action.of(Activity.gatherWood));
        if (action.of(Activity.build) > maxBuild) {
          return ValidationResult.invalid(
            'Not enough wood: each hour of building needs ${r.buildWoodCost} wood. '
            'You can build for at most $maxBuild hours today.',
          );
        }
        return const ValidationResult.ok();
    }
  }

  /// Steps 1–2 of the day: collect resources, then build with the wood.
  /// Used by the play screen to preview the day before it is played.
  static IslandState produceAndBuild(IslandState s, AllocateHoursAction a) {
    final r = s.rules;
    return s.copyWith(
      food: s.food + a.of(Activity.fish) * r.fishRate,
      water: s.water + a.of(Activity.collectWater) * r.waterRate,
      // Wood gathered today can be used today, so add first, then spend.
      wood: s.wood + a.of(Activity.gatherWood) * r.woodRate - a.of(Activity.build) * r.buildWoodCost,
      shelter: s.shelter + a.of(Activity.build) * r.buildRate,
    );
  }

  /// The possible night events, built from this game's rules.
  static EventDeck<IslandState> nightEvents(IslandRules r) => EventDeck<IslandState>(
    maxPerTurn: r.maxEventsPerNight,
    cards: [
      EventCard(
        event: GameEvent(
          id: 'storm',
          title: 'Storm!',
          description: 'Without a strong shelter, the storm ruined ${r.stormLoss} food and ${r.stormLoss} water.',
          probability: r.stormProb,
        ),
        // A shelter of 3 or more keeps you safe, so the storm can't hurt you.
        condition: (s) => s.shelter < r.safeShelter,
        effect: (s) => s.copyWith(food: s.food - r.stormLoss, water: s.water - r.stormLoss),
      ),
      EventCard(
        event: GameEvent(
          id: 'rain',
          title: 'Rain',
          description: 'Rain filled your containers: +${r.rainWater} water.',
          probability: r.rainProb,
        ),
        effect: (s) => s.copyWith(water: s.water + r.rainWater),
      ),
      EventCard(
        event: GameEvent(
          id: 'good_catch',
          title: 'Good catch',
          description: 'Fish swam into your trap overnight: +${r.goodCatchFood} food.',
          probability: r.goodCatchProb,
        ),
        effect: (s) => s.copyWith(food: s.food + r.goodCatchFood),
      ),
    ],
  );

  @override
  TurnResult<IslandState> applyTurn(IslandState state, IslandAction action, RandomSource rng) {
    final a = switch (action) {
      AllocateHoursAction() => action,
    };
    final r = state.rules;

    // (1) produce resources and (2) build shelter.
    var s = produceAndBuild(state, a);

    // (3) night event — luck, drawn after the player's choice.
    final drawn = nightEvents(r).draw(rng, s);
    for (final card in drawn) {
      s = card.apply(s);
    }

    // (4) eat and drink.
    s = s.copyWith(food: s.food - r.needFood, water: s.water - r.needWater);

    // (5) run out of food or water → game over. (6) otherwise the next day starts.
    final ranOut = s.food < 0 || s.water < 0;
    final lastDay = state.day >= r.days;
    final status = ranOut ? IslandStatus.lost : (lastDay ? IslandStatus.won : IslandStatus.playing);

    final entry = DayLog(
      day: state.day,
      hours: Map.unmodifiable(a.hours),
      eventId: drawn.isEmpty ? null : drawn.first.event.id,
      food: s.food,
      water: s.water,
      wood: s.wood,
      shelter: s.shelter,
    );
    s = s.copyWith(day: ranOut ? state.day : state.day + 1, status: status, log: [...state.log, entry]);

    return TurnResult(
      state: s,
      events: [for (final c in drawn) c.event],
      insights: _insights(a, s, drawn.map((c) => c.event.id).toList()),
    );
  }

  List<Insight> _insights(AllocateHoursAction a, IslandState s, List<String> eventIds) {
    final r = s.rules;
    final out = <Insight>[];

    // Opportunity cost of the activity the player spent the most time on.
    final costs = _costs.forgone(a.hours, r);
    if (costs.isNotEmpty) {
      final top = costs.keys.reduce((x, y) => a.of(x) >= a.of(y) ? x : y);
      out.add(
        Insight(
          title: 'Opportunity cost',
          body: _costs.describe(top, a.of(top), costs[top]!),
          kind: InsightKind.concept,
        ),
      );
    }

    if (eventIds.contains('storm')) {
      out.add(
        Insight(
          title: 'Shelter is an investment',
          body:
              'Building shelter costs hours today, but a shelter of ${r.safeShelter} '
              'would have protected you from that storm.',
          kind: InsightKind.warning,
        ),
      );
    }

    if (s.status == IslandStatus.playing) {
      if (s.food < r.needFood || s.water < r.needWater) {
        out.add(
          Insight(
            title: 'Running low',
            body:
                'Tonight you need ${r.needFood} food and ${r.needWater} water. '
                'You have ${s.food} food and ${s.water} water — plan your hours!',
            kind: InsightKind.warning,
          ),
        );
      }
    }
    return out;
  }

  /// Score = days survived × 10 + food + water + 2 × shelter.
  /// (Negative stocks count as 0 so running out isn't punished twice.)
  static double score(IslandState s) =>
      (s.daysSurvived * 10 + math.max(0, s.food) + math.max(0, s.water) + 2 * s.shelter).toDouble();

  @override
  GameOutcome evaluate(IslandState state) {
    final won = state.status == IslandStatus.won;
    final ranOutOf = [if (state.food < 0) 'food', if (state.water < 0) 'water'].join(' and ');
    return GameOutcome(
      type: won ? OutcomeType.win : OutcomeType.lose,
      score: score(state),
      summary: won
          ? 'A ship rescued you after ${state.rules.days} days! You kept ${state.food} food, '
                '${state.water} water and a shelter of ${state.shelter}.'
          : 'You ran out of $ranOutOf on day ${state.day}.',
      learningLine:
          'Time was scarce: every hour spent on one thing was an hour not spent on another. '
          'What you give up is the opportunity cost of your choice.',
    );
  }

  @override
  List<ChartSeries> charts(List<IslandState> history) {
    final log = history.isEmpty ? const <DayLog>[] : history.last.log;
    return [
      // Stacked bars: how the 10 hours were split each day.
      for (final a in Activity.values)
        ChartSeries(
          id: 'hours_${a.name}',
          label: a.label,
          kind: ChartKind.bar,
          group: 'Hours per day',
          points: [for (final d in log) ChartPoint(d.day.toDouble(), (d.hours[a] ?? 0).toDouble())],
        ),
      // Lines: stocks at the end of each day (day 0 = start).
      for (final (key, label, pick) in <(String, String, int Function(IslandState))>[
        ('food', 'Food', (s) => s.food),
        ('water', 'Water', (s) => s.water),
        ('shelter', 'Shelter', (s) => s.shelter),
      ])
        ChartSeries(
          id: key,
          label: label,
          group: 'Supplies',
          points: [for (var i = 0; i < history.length; i++) ChartPoint(i.toDouble(), pick(history[i]).toDouble())],
        ),
    ];
  }

  /// The "optimized answer" shown after the game (see [IslandReviewer]).
  @override
  PlayReview review(List<IslandState> history) => const IslandReviewer().review(history);

  @override
  Map<String, dynamic> toLog(IslandState s) => {
    'day': s.log.isEmpty ? 0 : s.log.last.day,
    'food': s.food,
    'water': s.water,
    'wood': s.wood,
    'shelter': s.shelter,
    'status': s.status.name,
    'event': s.log.isEmpty ? null : s.log.last.eventId,
  };
}
