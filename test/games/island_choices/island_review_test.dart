import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/random/random_source.dart';
import 'package:econplay/games/island_choices/domain/activity.dart';
import 'package:econplay/games/island_choices/domain/island_action.dart';
import 'package:econplay/games/island_choices/domain/island_choices_game.dart';
import 'package:econplay/games/island_choices/domain/island_review.dart';
import 'package:econplay/games/island_choices/domain/island_rules.dart';
import 'package:econplay/games/island_choices/domain/island_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// Dice that always rolls the same number: 0.99 = quiet nights, 0.0 = a storm every night.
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

/// Plays a whole game with the same plan every day.
List<IslandState> play(AllocateHoursAction plan, RandomSource rng) {
  const game = IslandChoicesGame();
  final history = [game.initialState(const GameConfig.empty(Difficulty.normal), rng)];
  while (!history.last.isOver) {
    history.add(game.applyTurn(history.last, plan, rng).state);
  }
  return history;
}

/// Every legal split of [r.hoursPerDay] hours, with no shortcuts (for checking the search).
Iterable<Map<Activity, int>> everySplit(IslandRules r) sync* {
  for (var f = 0; f <= r.hoursPerDay; f++) {
    for (var w = 0; w <= r.hoursPerDay - f; w++) {
      for (var g = 0; g <= r.hoursPerDay - f - w; g++) {
        yield {
          Activity.fish: f,
          Activity.collectWater: w,
          Activity.gatherWood: g,
          Activity.build: r.hoursPerDay - f - w - g,
        };
      }
    }
  }
}

void main() {
  const rules = IslandRules();

  test('quiet week: the best plan fishes just enough and collects water → score 190', () {
    // 70 hours in all. Eating needs 42 food: start 6 + 2 × 18 hours of fishing = 42.
    // The other 52 hours give 3 × 52 = 156 water; 6 + 156 − 42 = 120 water left.
    // Score = 7 × 10 + 0 food + 120 water + 2 × 0 shelter = 190.
    final best = IslandReviewer.bestPlan(rules, List.filled(7, null))!;
    expect(best.score, 190);
    expect(best.days.fold(0, (sum, d) => sum + d[Activity.fish]!), 18);
  });

  test('a storm every night: the best plan builds the safe shelter on day 1', () {
    final best = IslandReviewer.bestPlan(rules, List.filled(7, 'storm'))!;
    expect(best.days.first[Activity.build], 3);
    expect(best.days.fold(0, (sum, d) => sum + d[Activity.build]!), 3);
  });

  test('the search finds the same best score as trying every possible 2-day plan', () {
    const short = IslandRules(days: 2);
    const nights = ['storm', 'rain'];
    var bestByHand = -1;
    for (final d1 in everySplit(short)) {
      for (final d2 in everySplit(short)) {
        var food = short.startFood, water = short.startWater, wood = short.startWood, shelter = short.startShelter;
        var alive = true;
        for (final (day, h) in [(0, d1), (1, d2)]) {
          wood += h[Activity.gatherWood]! * short.woodRate;
          if (h[Activity.build]! * short.buildWoodCost > wood) {
            alive = false; // not enough wood: an illegal day
            break;
          }
          wood -= h[Activity.build]! * short.buildWoodCost;
          shelter += h[Activity.build]! * short.buildRate;
          food += h[Activity.fish]! * short.fishRate;
          water += h[Activity.collectWater]! * short.waterRate;
          if (nights[day] == 'storm' && shelter < short.safeShelter) {
            food -= short.stormLoss;
            water -= short.stormLoss;
          }
          if (nights[day] == 'rain') water += short.rainWater;
          food -= short.needFood;
          water -= short.needWater;
          if (food < 0 || water < 0) {
            alive = false;
            break;
          }
        }
        if (alive) {
          final score = short.days * 10 + food + water + 2 * shelter;
          if (score > bestByHand) bestByHand = score;
        }
      }
    }
    expect(IslandReviewer.bestPlan(short, nights)!.score, bestByHand);
  });

  test('review of a played game: best ≥ yours, one step per day, optimality 0–100', () {
    // DESIGN §7.1 test (a) plan every day: 3h fish, 2h water, 5h wood.
    final history = play(hours(fish: 3, water: 2, wood: 5), FixedRandom(0.99));
    final review = const IslandChoicesGame().review(history);
    expect(review.bestScore, greaterThanOrEqualTo(review.yourScore));
    expect(review.bestScore, 190);
    expect(review.steps, hasLength(7));
    expect(review.optimality, inInclusiveRange(0, 100));
    // 35 hours of wood that was never used → a tip about it.
    expect(review.tips.any((t) => t.contains('unused wood')), isTrue);
  });
}
