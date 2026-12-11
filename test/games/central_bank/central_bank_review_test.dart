import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/random/random_source.dart';
import 'package:econplay/games/central_bank/domain/central_bank_action.dart';
import 'package:econplay/games/central_bank/domain/central_bank_game.dart';
import 'package:econplay/games/central_bank/domain/central_bank_review.dart';
import 'package:econplay/games/central_bank/domain/economy_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// 0.99 = no shocks.
class FixedRandom extends RandomSource {
  FixedRandom(this.value);
  final double value;
  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => 0;
}

List<EconomyState> playAt(double rate) {
  const game = CentralBankGame();
  final rng = FixedRandom(0.99);
  final history = [game.initialState(const GameConfig.empty(Difficulty.normal), rng)];
  while (!history.last.isOver) {
    history.add(game.applyTurn(history.last, SetRateAction(rate), rng).state);
  }
  return history;
}

void main() {
  test('the replay gives exactly the same economy as the real game', () {
    final history = playAt(6);
    final replay = CentralBankReviewer.simulate(history.first, List.filled(12, 6), List.filled(12, null));
    expect(replay.inflation, closeTo(history.last.inflation, 1e-9));
    expect(CentralBankGame.score(replay), closeTo(CentralBankGame.score(history.last), 1e-9));
  });

  test('the search beats holding the rate at 6% and the best plan wins', () {
    final history = playAt(6);
    final review = const CentralBankGame().review(history);
    expect(review.bestScore, greaterThan(review.yourScore));
    expect(review.optimality, inInclusiveRange(0, 100));
    expect(review.steps, hasLength(12));

    final best = CentralBankReviewer.bestRates(history.first, List.filled(12, null));
    expect(CentralBankGame.isWin(best.end), isTrue);
    // Every rate is allowed: 0–15 in steps of 0.25.
    expect(best.rates.every((r) => CentralBankGame.isAllowedRate(history.first.params, r)), isTrue);
  });
}
