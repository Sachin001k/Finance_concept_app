import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/random/random_source.dart';
import 'package:econplay/games/two_island_trade/domain/bundle.dart';
import 'package:econplay/games/two_island_trade/domain/trade_action.dart';
import 'package:econplay/games/two_island_trade/domain/trade_review.dart';
import 'package:econplay/games/two_island_trade/domain/trade_rules.dart';
import 'package:econplay/games/two_island_trade/domain/trade_state.dart';
import 'package:econplay/games/two_island_trade/domain/two_island_trade_game.dart';
import 'package:flutter_test/flutter_test.dart';

class NoRandom extends RandomSource {
  @override
  double nextDouble() => 0.5;
  @override
  int nextInt(int max) => 0;
}

void main() {
  const rules = TradeRules();

  test('from 4h/4h alone, the best total gain is 10 (A fishes 6h, B picks coconuts all day)', () {
    // Alone: A 24 fish 12 coconuts, B 4 fish 8 coconuts (DESIGN §7.4).
    final best = TradeReviewer.best(rules, const Bundle(fish: 24, coconuts: 12), const Bundle(fish: 4, coconuts: 8))!;
    expect(best.gain, 10);
    expect(best.fishHoursA, 6);
    expect(best.fishHoursB, 0);
  });

  test('the DESIGN §7.4 worked example is 100% optimal', () {
    const game = TwoIslandTradeGame();
    final rng = NoRandom();
    final history = <TradeState>[game.initialState(const GameConfig.empty(Difficulty.normal), rng)];
    for (final TradeAction a in const [
      AllocateAction(fishHoursA: 4, fishHoursB: 4),
      AllocateAction(fishHoursA: 6, fishHoursB: 0),
      ProposeTradeAction(fishFromA: 11, coconutsFromB: 7),
      FinishReviewAction(),
    ]) {
      history.add(game.applyTurn(history.last, a, rng).state);
    }
    final review = game.review(history);
    expect(review.yourScore, 10);
    expect(review.bestScore, 10);
    expect(review.optimality, 100);
  });

  test('specialising the wrong way gets a comparative-advantage tip', () {
    const game = TwoIslandTradeGame();
    final rng = NoRandom();
    final history = <TradeState>[game.initialState(const GameConfig.empty(Difficulty.normal), rng)];
    for (final TradeAction a in const [
      AllocateAction(fishHoursA: 4, fishHoursB: 4),
      AllocateAction(fishHoursA: 2, fishHoursB: 8), // Big Island picks coconuts, Small Island fishes
      ProposeTradeAction(fishFromA: 0, coconutsFromB: 0),
      ProposeTradeAction(fishFromA: 0, coconutsFromB: 0),
      FinishReviewAction(),
    ]) {
      history.add(game.applyTurn(history.last, a, rng).state);
    }
    final review = game.review(history);
    expect(review.optimality, lessThan(100));
    expect(review.tips.first, contains('COMPARATIVE advantage'));
  });
}
