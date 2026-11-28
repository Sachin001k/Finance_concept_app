import 'dart:convert';
import 'dart:io';

import 'package:econplay/core/engine/chart_series.dart';
import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/engine/game_outcome.dart';
import 'package:econplay/core/random/random_source.dart';
import 'package:econplay/games/two_island_trade/domain/bundle.dart';
import 'package:econplay/games/two_island_trade/domain/island.dart';
import 'package:econplay/games/two_island_trade/domain/trade_action.dart';
import 'package:econplay/games/two_island_trade/domain/trade_deal.dart';
import 'package:econplay/games/two_island_trade/domain/trade_phase.dart';
import 'package:econplay/games/two_island_trade/domain/trade_rules.dart';
import 'package:econplay/games/two_island_trade/domain/trade_state.dart';
import 'package:econplay/games/two_island_trade/domain/two_island_trade_game.dart';
import 'package:flutter_test/flutter_test.dart';

/// This game has no luck, but the engine still wants a RandomSource.
class FixedRandom extends RandomSource {
  @override
  double nextDouble() => 0.5;
  @override
  int nextInt(int max) => 0;
}

void main() {
  const game = TwoIslandTradeGame();
  final rng = FixedRandom();
  final start = game.initialState(const GameConfig.empty(Difficulty.normal), rng);

  /// Plays one action after checking it is valid.
  TradeState play(TradeState s, TradeAction a) {
    final check = game.validate(s, a);
    expect(check.isValid, isTrue, reason: check.message);
    return game.applyTurn(s, a, rng).state;
  }

  /// Alone: 4/4 hours on both islands (DESIGN §7.4 baseline).
  TradeState afterAutarky() => play(start, const AllocateAction(fishHoursA: 4, fishHoursB: 4));

  /// Specialise: A fishes 6 h, B picks coconuts all 8 h.
  TradeState afterSpecialise() => play(afterAutarky(), const AllocateAction(fishHoursA: 6, fishHoursB: 0));

  test('defaults match DESIGN §7.4', () {
    expect(start.phase, TradePhase.autarky);
    expect(start.turn, 0);
    expect(start.isOver, isFalse);
    expect([start.a.fishPerHour, start.a.coconutsPerHour, start.a.hours], [6, 3, 8]);
    expect([start.b.fishPerHour, start.b.coconutsPerHour, start.b.hours], [1, 2, 8]);
    expect(start.a.name, 'Big Island');
    expect(start.b.name, 'Small Island');
  });

  group('formulas', () {
    test('production = rate × hours', () {
      expect(start.a.produce(4), const Bundle(fish: 24, coconuts: 12));
      expect(start.b.produce(4), const Bundle(fish: 4, coconuts: 8));
      expect(start.a.produce(6), const Bundle(fish: 36, coconuts: 6));
      expect(start.b.produce(0), const Bundle(fish: 0, coconuts: 16));
      expect([start.a.maxFish, start.a.maxCoconuts], [48, 24]);
      expect([start.b.maxFish, start.b.maxCoconuts], [8, 16]);
    });

    test('opportunity cost of 1 fish: A 0.5 coconut, B 2 coconuts', () {
      expect(start.a.opportunityCostOfFish, 0.5);
      expect(start.b.opportunityCostOfFish, 2);
      expect(start.a.opportunityCostOfCoconut, 2);
      expect(start.b.opportunityCostOfCoconut, 0.5);
    });

    test('fair terms of trade are strictly between 0.5 and 2', () {
      const r = TradeRules();
      expect([r.lowTerms, r.highTerms], [0.5, 2]);
      expect(r.isFairPrice(7 / 11), isTrue);
      expect(r.isFairPrice(0.5), isFalse);
      expect(r.isFairPrice(2), isFalse);
      expect(r.isFairPrice(0.3), isFalse);
      expect(r.isFairPrice(2.5), isFalse);
    });

    test('terms of trade = coconuts ÷ fish', () {
      expect(const TradeDeal(fishFromA: 11, coconutsFromB: 7).termsOfTrade, closeTo(0.636, 0.001));
      expect(const TradeDeal(fishFromA: 0, coconutsFromB: 3).termsOfTrade, 0);
    });

    test('formatAmount drops useless zeros', () {
      expect(formatAmount(0.5), '0.5');
      expect(formatAmount(2), '2');
      expect(formatAmount(7 / 11), '0.64');
    });
  });

  group('Bundle.dominates', () {
    const base = Bundle(fish: 24, coconuts: 12);
    test('more of one, same of the other → dominates', () {
      expect(const Bundle(fish: 25, coconuts: 12).dominates(base), isTrue);
      expect(const Bundle(fish: 24, coconuts: 13).dominates(base), isTrue);
      expect(const Bundle(fish: 25, coconuts: 13).dominates(base), isTrue);
    });
    test('equal does not dominate', () {
      expect(base.dominates(base), isFalse);
    });
    test('more of one but less of the other does not dominate', () {
      expect(const Bundle(fish: 30, coconuts: 11).dominates(base), isFalse);
      expect(const Bundle(fish: 23, coconuts: 20).dominates(base), isFalse);
    });
  });

  test('DESIGN §7.4 worked example: both islands better off, score 10', () {
    final s1 = afterAutarky();
    expect(s1.phase, TradePhase.specialise);
    expect(s1.autarkyA, const Bundle(fish: 24, coconuts: 12));
    expect(s1.autarkyB, const Bundle(fish: 4, coconuts: 8));

    final s2 = play(s1, const AllocateAction(fishHoursA: 6, fishHoursB: 0));
    expect(s2.phase, TradePhase.trade);
    expect(s2.prodA, const Bundle(fish: 36, coconuts: 6));
    expect(s2.prodB, const Bundle(fish: 0, coconuts: 16));

    final s3 = play(s2, const ProposeTradeAction(fishFromA: 11, coconutsFromB: 7));
    expect(s3.phase, TradePhase.review);
    expect(s3.deal!.termsOfTrade, closeTo(0.64, 0.01));
    expect(s3.finalA, const Bundle(fish: 25, coconuts: 13));
    expect(s3.finalB, const Bundle(fish: 11, coconuts: 9));
    expect(s3.aBetterOff, isTrue);
    expect(s3.bBetterOff, isTrue);
    expect(s3.isOver, isFalse);

    final s4 = play(s3, const FinishReviewAction());
    expect(s4.isOver, isTrue);
    expect(s4.turn, 4);
    final outcome = game.evaluate(s4);
    expect(outcome.type, OutcomeType.win);
    // A: +1 fish +1 coconut; B: +7 fish +1 coconut → 10.
    expect(outcome.score, 10);
  });

  group('phases cannot be skipped', () {
    test('cannot trade or finish while living alone', () {
      expect(game.validate(start, const ProposeTradeAction(fishFromA: 1, coconutsFromB: 1)).isValid, isFalse);
      expect(game.validate(start, const FinishReviewAction()).isValid, isFalse);
    });
    test('cannot trade or finish while specialising', () {
      final s = afterAutarky();
      expect(game.validate(s, const ProposeTradeAction(fishFromA: 1, coconutsFromB: 1)).isValid, isFalse);
      expect(game.validate(s, const FinishReviewAction()).isValid, isFalse);
    });
    test('cannot reallocate or finish during the trade', () {
      final s = afterSpecialise();
      expect(game.validate(s, const AllocateAction(fishHoursA: 1, fishHoursB: 1)).isValid, isFalse);
      expect(game.validate(s, const FinishReviewAction()).isValid, isFalse);
    });
    test('only Finish is allowed in review, nothing after the end', () {
      final review = play(afterSpecialise(), const ProposeTradeAction(fishFromA: 11, coconutsFromB: 7));
      expect(game.validate(review, const AllocateAction(fishHoursA: 1, fishHoursB: 1)).isValid, isFalse);
      expect(game.validate(review, const ProposeTradeAction(fishFromA: 1, coconutsFromB: 1)).isValid, isFalse);
      final done = play(review, const FinishReviewAction());
      expect(game.validate(done, const FinishReviewAction()).isValid, isFalse);
    });
  });

  group('invalid amounts', () {
    test('fishing hours must be 0 to 8', () {
      expect(game.validate(start, const AllocateAction(fishHoursA: 9, fishHoursB: 0)).isValid, isFalse);
      expect(game.validate(start, const AllocateAction(fishHoursA: 0, fishHoursB: -1)).isValid, isFalse);
      expect(game.validate(start, const AllocateAction(fishHoursA: 8, fishHoursB: 0)).isValid, isTrue);
    });
    test('cannot send more than was produced', () {
      final s = afterSpecialise(); // A made 36 fish, B made 16 coconuts.
      expect(game.validate(s, const ProposeTradeAction(fishFromA: 37, coconutsFromB: 1)).isValid, isFalse);
      expect(game.validate(s, const ProposeTradeAction(fishFromA: 1, coconutsFromB: 17)).isValid, isFalse);
      expect(game.validate(s, const ProposeTradeAction(fishFromA: -1, coconutsFromB: 1)).isValid, isFalse);
      expect(game.validate(s, const ProposeTradeAction(fishFromA: 36, coconutsFromB: 16)).isValid, isTrue);
    });
  });

  group('losing and retrying', () {
    // Price 3 coconuts per fish is above 2, so Small Island loses out.
    const badDeal = ProposeTradeAction(fishFromA: 4, coconutsFromB: 12);

    test('a bad trade with tries left stays in the trade phase', () {
      final s = play(afterSpecialise(), badDeal);
      expect(s.phase, TradePhase.trade);
      expect(s.tradeTries, 1);
      expect(s.triesLeft, 1);
      expect(s.bBetterOff, isFalse);
      final insights = game.applyTurn(afterSpecialise(), badDeal, rng).insights;
      expect(insights.map((i) => i.title), contains('Try again'));
    });

    test('a good trade on the retry still wins', () {
      final s = play(play(afterSpecialise(), badDeal), const ProposeTradeAction(fishFromA: 11, coconutsFromB: 7));
      expect(s.phase, TradePhase.review);
      expect(game.evaluate(play(s, const FinishReviewAction())).type, OutcomeType.win);
    });

    test('out of tries → review and lose; negative gains offset, score never below 0', () {
      final s = play(play(afterSpecialise(), badDeal), badDeal);
      expect(s.phase, TradePhase.review);
      final done = play(s, const FinishReviewAction());
      final outcome = game.evaluate(done);
      expect(outcome.type, OutcomeType.lose);
      expect(outcome.summary, contains('Small Island'));
      // A: 32 fish 18 coconuts vs 24/12 → +14. B: 4 fish 4 coconuts vs 4/8 → −4. Total 10.
      expect(outcome.score, 10);

      // Trading nothing after a bad specialisation loses points: clamp at 0.
      var t = afterAutarky();
      t = play(t, const AllocateAction(fishHoursA: 0, fishHoursB: 8)); // the wrong way round
      expect(TwoIslandTradeGame.score(t.copyWith(deal: const TradeDeal(fishFromA: 0, coconutsFromB: 0))), 0);
    });
  });

  test('the JSON config loads and difficulty changes the tries', () {
    final json = jsonDecode(File('assets/config/two_island_trade.json').readAsStringSync()) as Map<String, dynamic>;
    final normal = TradeRules.fromConfig(GameConfig.fromJson(json, Difficulty.normal));
    final easy = TradeRules.fromConfig(GameConfig.fromJson(json, Difficulty.easy));
    final hard = TradeRules.fromConfig(GameConfig.fromJson(json, Difficulty.hard));
    expect(normal.a.name, 'Big Island');
    expect([normal.a.fishPerHour, normal.a.coconutsPerHour, normal.a.hours], [6, 3, 8]);
    expect([normal.b.fishPerHour, normal.b.coconutsPerHour, normal.b.hours], [1, 2, 8]);
    expect(normal.maxTradeTries, 2);
    expect(easy.maxTradeTries, greaterThan(normal.maxTradeTries));
    expect(hard.maxTradeTries, 1);
    expect(hard.showHints, isFalse);
  });

  test('insights explain opportunity cost after living alone', () {
    final insights = game.applyTurn(start, const AllocateAction(fishHoursA: 4, fishHoursB: 4), rng).insights;
    final oc = insights.firstWhere((i) => i.title == 'Opportunity cost of 1 fish');
    expect(oc.body, contains('0.5 coconut'));
    expect(oc.body, contains('2 coconuts'));
    final spec = game.applyTurn(afterAutarky(), const AllocateAction(fishHoursA: 6, fishHoursB: 0), rng).insights;
    expect(spec.first.title, 'The pie got bigger!');
    expect(spec.last.body, contains('between 0.5 and 2'));
  });

  test('charts: a frontier line per island plus alone/after-trade dots', () {
    final review = play(afterSpecialise(), const ProposeTradeAction(fishFromA: 11, coconutsFromB: 7));
    final series = game.charts([start, review]);
    final ppfA = series.firstWhere((c) => c.id == 'ppf_A');
    expect(ppfA.points.map((p) => (p.x, p.y)), [(0.0, 24.0), (48.0, 0.0)]);
    final finalB = series.firstWhere((c) => c.id == 'final_B');
    expect(finalB.kind, ChartKind.scatter);
    expect((finalB.points.single.x, finalB.points.single.y), (11.0, 9.0));
    expect(game.charts([start]).length, 2); // only the two frontier lines
  });
}
