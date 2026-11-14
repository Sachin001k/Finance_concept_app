import 'dart:convert';
import 'dart:io';

import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/engine/game_outcome.dart';
import 'package:econplay/core/random/random_source.dart';
import 'package:econplay/games/island_choices/domain/activity.dart';
import 'package:econplay/games/island_choices/domain/island_action.dart';
import 'package:econplay/games/island_choices/domain/island_choices_game.dart';
import 'package:econplay/games/island_choices/domain/island_rules.dart';
import 'package:econplay/games/island_choices/domain/island_state.dart';
import 'package:econplay/games/island_choices/domain/opportunity_cost.dart';
import 'package:flutter_test/flutter_test.dart';

/// Dice that always rolls the same number: 0.99 = no events, 0.0 = first allowed event.
class FixedRandom extends RandomSource {
  FixedRandom(this.value);
  final double value;
  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => 0;
}

AllocateHoursAction hours({int fish = 0, int water = 0, int wood = 0, int build = 0}) => AllocateHoursAction({
  Activity.fish: fish,
  Activity.collectWater: water,
  Activity.gatherWood: wood,
  Activity.build: build,
});

void main() {
  const game = IslandChoicesGame();
  final start = game.initialState(const GameConfig.empty(Difficulty.normal), FixedRandom(0.99));
  final noEvents = FixedRandom(0.99);

  test('defaults match DESIGN §7.1', () {
    expect([start.day, start.food, start.water, start.wood, start.shelter], [1, 6, 6, 0, 0]);
    expect(start.rules.hoursPerDay, 10);
    expect(start.rules.days, 7);
  });

  test('(a) 3h fish + 2h water + 5h wood → 12/12/10 before night, 6/6 after', () {
    final plan = hours(fish: 3, water: 2, wood: 5);
    final beforeNight = IslandChoicesGame.produceAndBuild(start, plan);
    expect([beforeNight.food, beforeNight.water, beforeNight.wood], [12, 12, 10]);

    final after = game.applyTurn(start, plan, noEvents).state;
    expect([after.food, after.water, after.wood], [6, 6, 10]);
    expect(after.day, 2);
    expect(after.status, IslandStatus.playing);
  });

  group('(b) validation', () {
    test('hours must add up to 10', () {
      expect(game.validate(start, hours(fish: 3, water: 2, wood: 4)).isValid, isFalse);
      expect(game.validate(start, hours(fish: 3, water: 2, wood: 6)).isValid, isFalse);
      expect(game.validate(start, hours(fish: 3, water: 2, wood: 5)).isValid, isTrue);
    });

    test('hours cannot be negative', () {
      expect(game.validate(start, hours(fish: 12, water: -2)).isValid, isFalse);
    });

    test('build hours ≤ ⌊(wood + 2·woodHours)/2⌋ — wood gathered today counts', () {
      // 0 wood in stock + 4h gathering = 8 wood → at most 4h building.
      expect(game.validate(start, hours(wood: 4, build: 4, fish: 2)).isValid, isTrue);
      expect(game.validate(start, hours(wood: 4, build: 5, fish: 1)).isValid, isFalse);
      // With 3 wood in stock and no gathering → ⌊3/2⌋ = 1h.
      final withWood = start.copyWith(wood: 3);
      expect(game.validate(withWood, hours(build: 1, fish: 9)).isValid, isTrue);
      expect(game.validate(withWood, hours(build: 2, fish: 8)).isValid, isFalse);
    });
  });

  test('building turns wood into shelter', () {
    final s = IslandChoicesGame.produceAndBuild(start, hours(wood: 4, build: 3, fish: 3));
    expect(s.wood, 8 - 6);
    expect(s.shelter, 3);
  });

  group('(c) storm', () {
    final plan = hours(fish: 5, water: 5);

    test('with shelter 2 subtracts 3 food and 3 water', () {
      final s2 = start.copyWith(shelter: 2);
      final calm = game.applyTurn(s2, plan, noEvents);
      final stormy = game.applyTurn(s2, plan, FixedRandom(0.0)); // first card = storm
      expect(stormy.events.single.id, 'storm');
      expect(stormy.state.food, calm.state.food - 3);
      expect(stormy.state.water, calm.state.water - 3);
      expect(stormy.state.log.last.eventId, 'storm');
    });

    test('cannot happen with shelter 3 (rain comes instead)', () {
      final s3 = start.copyWith(shelter: 3);
      final result = game.applyTurn(s3, plan, FixedRandom(0.0));
      expect(result.events.single.id, 'rain');
    });
  });

  test('(d) a seeded 7-day run is reproducible', () {
    List<String> play(int seed) {
      final rng = SeededRandom(seed);
      var s = game.initialState(const GameConfig.empty(Difficulty.normal), rng);
      final plan = hours(fish: 3, water: 2, wood: 3, build: 2);
      final out = <String>[];
      while (!s.isOver) {
        s = game.applyTurn(s, plan, rng).state;
        final d = s.log.last;
        out.add('${d.day}:${d.food}/${d.water}/${d.wood}/${d.shelter}/${d.eventId}');
      }
      return out;
    }

    expect(play(2026), play(2026));
    expect(play(2026), isNotEmpty);
  });

  group('winning, losing and score', () {
    test('running out of water loses on that day', () {
      // Starting with 5 water and fetching none: 5 − 6 = −1 at night.
      final result = game.applyTurn(start.copyWith(water: 5), hours(fish: 10), noEvents);
      expect(result.state.status, IslandStatus.lost);
      expect(result.state.day, 1);
      final outcome = game.evaluate(result.state);
      expect(outcome.type, OutcomeType.lose);
      expect(outcome.summary, contains('water'));
      // 0 days survived, food 6+20-6=20, water counted as 0.
      expect(outcome.score, 20);
    });

    test('surviving all 7 days wins; score = 7×10 + food + water + 2×shelter', () {
      var s = start;
      for (var i = 0; i < 7; i++) {
        s = game.applyTurn(s, hours(fish: 3, water: 2, wood: 5), noEvents).state;
      }
      expect(s.status, IslandStatus.won);
      // Each day is break-even (6/6), and wood piles up 10 per day.
      expect([s.food, s.water, s.wood, s.shelter], [6, 6, 70, 0]);
      expect(game.evaluate(s).score, 70 + 6 + 6);
      expect(game.evaluate(s).type, OutcomeType.win);
    });
  });

  test('opportunity cost: 4 hours fishing cost 12 water (or 8 wood)', () {
    const calc = OpportunityCostCalculator();
    final costs = calc.forgone({Activity.fish: 4}, const IslandRules());
    final options = costs[Activity.fish]!;
    expect(options.first.activity, Activity.collectWater);
    expect(options.first.amount, 12);
    expect(options[1].amount, 8);
    expect(
      calc.describe(Activity.fish, 4, options),
      startsWith('Your 4 hours fishing cost you 12 water (or 8 wood'),
    );
  });

  test('every turn gives an opportunity-cost insight', () {
    final result = game.applyTurn(start, hours(fish: 3, water: 2, wood: 5), noEvents);
    expect(result.insights.first.body, contains('gathering wood cost you 15 water'));
  });

  test('the JSON config loads and Hard makes storms more likely', () {
    final json =
        jsonDecode(File('assets/config/island_choices.json').readAsStringSync()) as Map<String, dynamic>;
    final normal = IslandRules.fromConfig(GameConfig.fromJson(json, Difficulty.normal));
    final hard = IslandRules.fromConfig(GameConfig.fromJson(json, Difficulty.hard));
    expect(normal.stormProb, 0.25);
    expect(normal.fishRate, 2);
    expect(normal.needWater, 6);
    expect(hard.stormProb, greaterThan(normal.stormProb));
  });

  test('charts: one bar series per activity, food/water/shelter lines', () {
    final s1 = game.applyTurn(start, hours(fish: 3, water: 2, wood: 5), noEvents).state;
    final series = game.charts([start, s1]);
    expect(series.where((c) => c.group == 'Hours per day'), hasLength(4));
    final food = series.firstWhere((c) => c.id == 'food');
    expect(food.points.map((p) => p.y), [6, 6]);
  });
}
