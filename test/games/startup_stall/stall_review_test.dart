import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/random/random_source.dart';
import 'package:econplay/games/startup_stall/domain/day_conditions.dart';
import 'package:econplay/games/startup_stall/domain/stall_action.dart';
import 'package:econplay/games/startup_stall/domain/stall_review.dart';
import 'package:econplay/games/startup_stall/domain/stall_rules.dart';
import 'package:econplay/games/startup_stall/domain/stall_state.dart';
import 'package:econplay/games/startup_stall/domain/startup_stall_game.dart';
import 'package:flutter_test/flutter_test.dart';

/// 0.5 → normal weather, no exam, forecast right, noise exactly 1.0.
class FixedRandom extends RandomSource {
  FixedRandom(this.value);
  final double value;
  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => 0;
}

const normalDay = DayConditions(weather: Weather.normal, examDay: false, forecast: Weather.normal);

List<StallState> playAt(double price, int quantity) {
  const game = StartupStallGame();
  final rng = FixedRandom(0.5);
  final history = [game.initialState(const GameConfig.empty(Difficulty.normal), rng)];
  while (!history.last.isOver) {
    history.add(game.applyTurn(history.last, DailyPlanAction(price: price, quantity: quantity), rng).state);
  }
  return history;
}

void main() {
  const rules = StallRules();

  test('best normal day: ₹35 × 28 cups → profit ₹360 (DESIGN §7.3 test b)', () {
    // N = round((80 − 1.5 × 35) × 1.0) = round(27.5) = 28. Profit = 35·28 − 200 − 15·28 = 360.
    final best = StallReviewer.bestDay(rules, normalDay, 1.0, 500);
    expect(best.price, 35);
    expect(best.quantity, 28);
    expect(best.profit, 360);
  });

  test('cash limits the cups: with ₹150 you can buy ingredients for only 10', () {
    final best = StallReviewer.bestDay(rules, normalDay, 1.0, 150);
    expect(best.quantity, lessThanOrEqualTo(10));
  });

  test('a full game at the best plan is 100% optimal; a wasteful plan is not', () {
    final good = const StartupStallGame().review(playAt(35, 28));
    expect(good.optimality, closeTo(100, 1e-9));

    final wasteful = const StartupStallGame().review(playAt(25, 60));
    expect(wasteful.bestScore, greaterThan(wasteful.yourScore));
    expect(wasteful.optimality, lessThan(100));
    expect(wasteful.tips.any((t) => t.contains('threw away')), isTrue);
    expect(wasteful.steps, hasLength(rules.days));
  });

  test('the lesson matches the mistake: bankrupt → fixed costs, too dear → price trade-off', () {
    // 60 cups at ₹25 loses money every day until the stall goes bankrupt.
    expect(const StartupStallGame().review(playAt(25, 60)).lesson, startsWith('Fixed costs'));
    // ₹45 still makes a profit (13 customers), but is ₹10 above the best price.
    expect(const StartupStallGame().review(playAt(45, 12)).lesson, startsWith('Price trade-off'));
    // The best plan has no mistakes, so it gets the main idea: profit = revenue − cost.
    expect(const StartupStallGame().review(playAt(35, 28)).lesson, startsWith('Profit ='));
  });

  test('luck is recovered from the customers who came', () {
    final day = StartupStallGame.planDay(
      StallState(rules: rules, day: 1, cash: 500, next: normalDay),
      const DailyPlanAction(price: 30, quantity: 40),
      conditions: normalDay,
      noise: 1.1,
    );
    // Expected with no luck: 80 − 1.5 × 30 = 35; 1.1 × 35 = 38.5 → 39 customers.
    expect(StallReviewer.luckOf(rules, day), closeTo(1.1, 0.02));
  });
}
