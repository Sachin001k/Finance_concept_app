import 'dart:convert';
import 'dart:io';

import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/engine/game_outcome.dart';
import 'package:econplay/core/random/random_source.dart';
import 'package:econplay/games/market_day/domain/market_action.dart';
import 'package:econplay/games/market_day/domain/market_day_game.dart';
import 'package:econplay/games/market_day/domain/market_rules.dart';
import 'package:econplay/games/market_day/domain/market_shock.dart';
import 'package:econplay/games/market_day/domain/market_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// Dice that always rolls the same number: 0.99 = no shock, 0.0 = a shock
/// happens and the first one still available is picked.
class FixedRandom extends RandomSource {
  FixedRandom(this.value);
  final double value;
  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => 0;
}

void main() {
  const game = MarketDayGame();
  final noShocks = FixedRandom(0.99);
  final alwaysShock = FixedRandom(0.0);
  final start = game.initialState(const GameConfig.empty(Difficulty.normal), noShocks);

  /// Plays [prices] one round after another with [rng].
  MarketState play(MarketState s, List<int> prices, RandomSource rng) {
    for (final p in prices) {
      s = game.applyTurn(s, SetPriceAction(p), rng).state;
    }
    return s;
  }

  test('defaults match DESIGN §7.2', () {
    final r = start.rules;
    expect([r.demandA, r.demandB, r.supplyC, r.supplyD], [100, 2, 10, 1]);
    expect([r.rounds, r.minPrice, r.maxPrice, r.shockStartRound], [8, 5, 60, 3]);
    expect(r.winAvgBalance, 80);
    expect(start.round, 1);
    expect(start.newShock, isNull);
  });

  test('(a) defaults give P* = 30, Q* = 40', () {
    expect(start.market.equilibriumPrice, 30);
    expect(start.market.equilibriumQuantity, 40);
  });

  test('(b) Festival (a + 30) gives P* = 40, Q* = 50', () {
    final festival = MarketShock.defaults.firstWhere((s) => s.id == 'festival');
    final m = festival.applyTo(start.market);
    expect(m.demandA, 130);
    expect(m.equilibriumPrice, 40);
    expect(m.equilibriumQuantity, 50);
  });

  test('(c) price 30 → balance 100, no shortage or surplus', () {
    final x = MarketDayGame.playRound(start, 30);
    expect([x.quantityDemanded, x.quantitySupplied, x.traded], [40, 40, 40]);
    expect([x.shortage, x.surplus], [0, 0]);
    expect(x.balance, 100);
  });

  test('(d) price 40 → Qd 20, Qs 50, balance 40, surplus 30', () {
    final x = MarketDayGame.playRound(start, 40);
    expect(x.quantityDemanded, 20);
    expect(x.quantitySupplied, 50);
    expect(x.traded, 20);
    expect(x.surplus, 30);
    expect(x.shortage, 0);
    expect(x.balance, closeTo(40, 1e-9));
  });

  group('more formula checks', () {
    test('price 20 → Qd 60, Qs 30, shortage 30, balance 50', () {
      final x = MarketDayGame.playRound(start, 20);
      expect([x.quantityDemanded, x.quantitySupplied], [60, 30]);
      expect(x.shortage, 30);
      expect(x.traded, 30);
      expect(x.balance, 50);
    });

    test('quantities never go below 0 (price 60: nobody buys)', () {
      final x = MarketDayGame.playRound(start, 60);
      expect(x.quantityDemanded, 0);
      expect(x.quantitySupplied, 70);
      expect(x.balance, 0);
    });

    test('balance score stays in 0–100 and handles an empty market', () {
      expect(MarketDayGame.balanceScore(0, 0), 100);
      expect(MarketDayGame.balanceScore(0, 10), 0);
      expect(MarketDayGame.balanceScore(30, 60), 50);
    });

    test('a bad harvest (c − 15) raises P* to 35', () {
      final harvest = MarketShock.defaults.firstWhere((s) => s.id == 'bad_harvest');
      expect(harvest.applyTo(start.market).equilibriumPrice, 35);
    });
  });

  group('validation', () {
    test('price must be within 5–60', () {
      expect(game.validate(start, const SetPriceAction(4)).isValid, isFalse);
      expect(game.validate(start, const SetPriceAction(61)).isValid, isFalse);
      expect(game.validate(start, const SetPriceAction(5)).isValid, isTrue);
      expect(game.validate(start, const SetPriceAction(60)).isValid, isTrue);
      expect(game.validate(start, const SetPriceAction(61)).message, contains('₹5'));
    });

    test('no moves after the last round', () {
      final over = play(start, List.filled(8, 30), noShocks);
      expect(over.isOver, isTrue);
      expect(game.validate(over, const SetPriceAction(30)).isValid, isFalse);
    });
  });

  group('shocks', () {
    test('no shock can hit before round 3, even with lucky dice', () {
      final r1 = game.applyTurn(start, const SetPriceAction(30), alwaysShock);
      expect(r1.state.round, 2);
      expect(r1.state.newShock, isNull);
      expect(r1.events, isEmpty);
    });

    test('the shock for round 3 is drawn in round 2 and announced in the state', () {
      final round2 = play(start, [30], noShocks);
      final result = game.applyTurn(round2, const SetPriceAction(30), alwaysShock);
      final s = result.state;
      expect(s.round, 3);
      expect(s.newShock?.id, 'festival');
      expect(s.market.equilibriumPrice, 40);
      expect(s.previousMarket?.equilibriumPrice, 30);
      expect(result.events.single.id, 'festival');
      expect(result.insights.last.body, 'Demand shifted right — the equilibrium price rose from ₹30 to ₹40.');
      // Round 2 itself was still played in the old market.
      expect(s.results.last.equilibriumPrice, 30);
    });

    test('shocks persist and stack; each shock happens only once', () {
      final round3 = game.applyTurn(play(start, [30], noShocks), const SetPriceAction(30), alwaysShock).state;
      // Round 3 is played in the festival market (P* = 40) and the next shock arrives.
      final round4 = game.applyTurn(round3, const SetPriceAction(40), alwaysShock).state;
      expect(round4.results.last.balance, 100);
      expect(round4.newShock?.id, 'bad_harvest'); // festival is used up
      expect(round4.market.demandA, 130); // festival still there
      expect(round4.market.supplyC, -5); // 10 − 15
      expect(round4.shocksSoFar.map((s) => s.id), ['festival', 'bad_harvest']);

      // A quiet round: the news is cleared but the lines stay shifted.
      final round5 = game.applyTurn(round4, const SetPriceAction(45), noShocks).state;
      expect(round5.newShock, isNull);
      expect(round5.previousMarket, isNull);
      expect(round5.market.demandA, 130);
      expect(round5.market.supplyC, -5);
    });

    test('no shock is drawn after the last round', () {
      final round8 = play(start, List.filled(7, 30), noShocks);
      final result = game.applyTurn(round8, const SetPriceAction(30), alwaysShock);
      expect(result.state.isOver, isTrue);
      expect(result.events, isEmpty);
    });

    test('on Hard the shock insight gives the direction but not the new price', () {
      const hard = GameConfig(difficulty: Difficulty.hard, params: {'showCurves': false});
      final s = play(game.initialState(hard, noShocks), [30], noShocks);
      final result = game.applyTurn(s, const SetPriceAction(30), alwaysShock);
      expect(result.insights.last.body, contains('will rise'));
      expect(result.insights.last.body, isNot(contains('₹40')));
    });

    test('a shock in round 1 is possible if the config says so', () {
      const early = GameConfig(difficulty: Difficulty.normal, params: {'shockStartRound': 1});
      final s = game.initialState(early, alwaysShock);
      expect(s.newShock?.id, 'festival');
      expect(s.market.demandA, 130);
    });
  });

  group('insights', () {
    test('price above P* → surplus; below → shortage; at P* → perfect', () {
      expect(game.applyTurn(start, const SetPriceAction(40), noShocks).insights.first.title, startsWith('Surplus'));
      expect(game.applyTurn(start, const SetPriceAction(20), noShocks).insights.first.title, startsWith('Shortage'));
      expect(game.applyTurn(start, const SetPriceAction(30), noShocks).insights.first.title, 'Perfect balance!');
    });
  });

  group('winning, losing and score', () {
    test('8 rounds at the equilibrium price → win with score 100', () {
      final s = play(start, List.filled(8, 30), noShocks);
      expect(s.isOver, isTrue);
      final outcome = game.evaluate(s);
      expect(outcome.type, OutcomeType.win);
      expect(outcome.score, 100);
    });

    test('8 rounds at ₹40 → average 40, lose', () {
      final s = play(start, List.filled(8, 40), noShocks);
      final outcome = game.evaluate(s);
      expect(outcome.type, OutcomeType.lose);
      expect(outcome.score, closeTo(40, 1e-9));
      expect(outcome.summary, contains('80'));
    });

    test('average 75 loses, average 85 wins, and reaching the target exactly wins', () {
      // Four rounds at ₹30 (100 each) and four at ₹20 (50 each) → 75.
      final lose = play(start, [30, 30, 30, 30, 20, 20, 20, 20], noShocks);
      expect(lose.averageBalance, 75);
      expect(game.evaluate(lose).type, OutcomeType.lose);
      // Six rounds of 100 and two of 40 → 680 / 8 = 85.
      final win = play(start, [30, 30, 30, 30, 30, 30, 40, 40], noShocks);
      expect(win.averageBalance, closeTo(85, 1e-9));
      expect(game.evaluate(win).type, OutcomeType.win);
      // With a target of 75, an average of exactly 75 is enough (≥, not >).
      const easyTarget = GameConfig(difficulty: Difficulty.normal, params: {'winAvgBalance': 75});
      final edge = play(game.initialState(easyTarget, noShocks), [30, 30, 30, 30, 20, 20, 20, 20], noShocks);
      expect(game.evaluate(edge).type, OutcomeType.win);
    });

    test('average and best-possible average after one round at ₹40', () {
      final s = play(start, [40], noShocks);
      expect(s.averageBalance, closeTo(40, 1e-9));
      // (40 + 7 × 100) / 8 = 92.5: a win is still possible.
      expect(s.bestPossibleAverage, closeTo(92.5, 1e-9));
    });
  });

  test('a seeded 8-round run is reproducible', () {
    List<String> run(int seed) {
      final rng = SeededRandom(seed);
      var s = game.initialState(const GameConfig.empty(Difficulty.hard), rng);
      final out = <String>[];
      while (!s.isOver) {
        s = game.applyTurn(s, const SetPriceAction(32), rng).state;
        out.add('${s.results.last.balance.toStringAsFixed(2)}/${s.newShock?.id}');
      }
      return out;
    }

    expect(run(2026), run(2026));
    expect(run(2026), hasLength(8));
  });

  test('the JSON config loads, with difficulty and shock settings', () {
    final json = jsonDecode(File('assets/config/market_day.json').readAsStringSync()) as Map<String, dynamic>;
    final easy = MarketRules.fromConfig(GameConfig.fromJson(json, Difficulty.easy));
    final normal = MarketRules.fromConfig(GameConfig.fromJson(json, Difficulty.normal));
    final hard = MarketRules.fromConfig(GameConfig.fromJson(json, Difficulty.hard));
    expect(normal.startCurves.equilibriumPrice, 30);
    expect([normal.rounds, normal.minPrice, normal.maxPrice], [8, 5, 60]);
    expect([easy.shockProbability, normal.shockProbability, hard.shockProbability], [0.2, 0.35, 0.5]);
    expect([easy.showCurves, normal.showCurves, hard.showCurves], [true, true, false]);
    expect(normal.shocks.map((s) => s.id), ['festival', 'bad_harvest', 'new_sellers', 'cheap_rumour']);
    expect(normal.shocks[0].demandA, 30);
    expect(normal.shocks[1].supplyC, -15);
    expect(normal.shocks[2].supplyC, 15);
    expect(normal.shocks[3].demandA, -20);
  });

  test('charts: player price vs equilibrium price, and balance bars', () {
    final s1 = game.applyTurn(start, const SetPriceAction(40), noShocks).state;
    final series = game.charts([start, s1]);
    expect(series.firstWhere((c) => c.id == 'price').points.single.y, 40);
    expect(series.firstWhere((c) => c.id == 'equilibrium').points.single.y, 30);
    expect(series.firstWhere((c) => c.id == 'balance').points.single.y, closeTo(40, 1e-9));
  });

  test('toLog records the round', () {
    final s1 = game.applyTurn(start, const SetPriceAction(40), noShocks).state;
    final log = game.toLog(s1);
    expect(log['round'], 1);
    expect(log['price'], 40);
    expect(log['qd'], 20);
    expect(const SetPriceAction(40).toJson(), {'price': 40});
  });
}
