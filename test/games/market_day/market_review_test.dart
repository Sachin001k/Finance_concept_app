import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/random/random_source.dart';
import 'package:econplay/games/market_day/domain/market_action.dart';
import 'package:econplay/games/market_day/domain/market_day_game.dart';
import 'package:econplay/games/market_day/domain/market_review.dart';
import 'package:econplay/games/market_day/domain/market_rules.dart';
import 'package:econplay/games/market_day/domain/market_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// 0.99 = no shocks ever.
class FixedRandom extends RandomSource {
  FixedRandom(this.value);
  final double value;
  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => 0;
}

List<MarketState> playAt(int price) {
  const game = MarketDayGame();
  final rng = FixedRandom(0.99);
  final history = [game.initialState(const GameConfig.empty(Difficulty.normal), rng)];
  while (!history.last.isOver) {
    history.add(game.applyTurn(history.last, SetPriceAction(price), rng).state);
  }
  return history;
}

void main() {
  const rules = MarketRules();

  test('best price is the equilibrium: ₹30 by default, ₹40 after the festival (DESIGN §7.2)', () {
    expect(MarketReviewer.bestPrice(rules.startCurves, 5, 60), 30);
    expect(MarketReviewer.bestPrice(rules.startCurves.shifted(demandA: 30), 5, 60), 40);
  });

  test('pricing ₹40 every round scores 40 of a possible 100 → 40% optimal', () {
    // DESIGN §7.2 test (d): at ₹40, Qd 20 and Qs 50 → balance 40.
    final review = const MarketDayGame().review(playAt(40));
    expect(review.yourScore, closeTo(40, 1e-9));
    expect(review.bestScore, closeTo(100, 1e-9));
    expect(review.optimality, closeTo(40, 1e-9));
    expect(review.steps, hasLength(8));
    expect(review.tips.first, contains('above the balance price'));
  });

  test('pricing at the equilibrium every round is 100% optimal', () {
    final review = const MarketDayGame().review(playAt(30));
    expect(review.optimality, 100);
    expect(review.steps.every((s) => s.matchedBest), isTrue);
  });

  test('the lesson matches the mistake: too dear → surplus, too cheap → shortage, perfect → equilibrium', () {
    expect(const MarketDayGame().review(playAt(40)).lesson, startsWith('Surplus'));
    expect(const MarketDayGame().review(playAt(20)).lesson, startsWith('Shortage'));
    expect(const MarketDayGame().review(playAt(30)).lesson, startsWith('At the equilibrium'));
  });
}
