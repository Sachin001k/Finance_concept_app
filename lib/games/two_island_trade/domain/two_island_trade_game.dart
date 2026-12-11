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
import '../../../core/random/random_source.dart';
import 'bundle.dart';
import 'island.dart';
import 'trade_action.dart';
import 'trade_deal.dart';
import 'trade_phase.dart';
import 'trade_rules.dart';
import 'trade_state.dart';
import 'trade_review.dart';

/// Game 4 — Two-Island Trade (DESIGN.md §7.4).
///
/// Teaches **comparative advantage**: even if one island is better at making
/// everything, both islands can end up with more if each specialises in what
/// it gives up least to make, and then they trade.
///
/// Turns: 1 Alone → 2 Specialise → 3 Trade (retry allowed while tries are
/// left) → 4 Review → finished. There is no luck in this game.
class TwoIslandTradeGame extends EconGame<TradeState, TradeAction> {
  const TwoIslandTradeGame();

  static const String id = 'two_island_trade';

  @override
  GameInfo get info => const GameInfo(
    id: id,
    title: 'Two-Island Trade',
    pitch: 'Big Island is better at everything. Can trading still help both islands?',
    econConcept: 'Comparative advantage & gains from trade',
    mathConcept: 'Ratios & production possibility frontiers',
    engConcept: 'Specialisation & multi-step workflows',
    difficulty: 3,
    iconName: 'trade',
  );

  @override
  TradeState initialState(GameConfig config, RandomSource rng) => TradeState(rules: TradeRules.fromConfig(config));

  @override
  ValidationResult validate(TradeState state, TradeAction action) {
    if (state.isOver) return const ValidationResult.invalid('The game is over.');
    switch (action) {
      case AllocateAction():
        if (state.phase != TradePhase.autarky && state.phase != TradePhase.specialise) {
          return ValidationResult.invalid(_wrongPhase(state.phase));
        }
        for (final (island, h) in [(state.a, action.fishHoursA), (state.b, action.fishHoursB)]) {
          if (h < 0 || h > island.hours) {
            return ValidationResult.invalid(
              '${island.name} has ${island.hours} hours: fishing hours must be 0 to ${island.hours}.',
            );
          }
        }
        return const ValidationResult.ok();
      case ProposeTradeAction():
        if (state.phase != TradePhase.trade) return ValidationResult.invalid(_wrongPhase(state.phase));
        final prodA = state.prodA!, prodB = state.prodB!;
        if (action.fishFromA < 0 || action.coconutsFromB < 0) {
          return const ValidationResult.invalid('Trade amounts cannot be negative.');
        }
        if (action.fishFromA > prodA.fish) {
          return ValidationResult.invalid('${state.a.name} only has ${prodA.fish} fish to send.');
        }
        if (action.coconutsFromB > prodB.coconuts) {
          return ValidationResult.invalid('${state.b.name} only has ${prodB.coconuts} coconuts to send.');
        }
        return const ValidationResult.ok();
      case FinishReviewAction():
        if (state.phase != TradePhase.review) return ValidationResult.invalid(_wrongPhase(state.phase));
        return const ValidationResult.ok();
    }
  }

  /// The message shown when an action doesn't fit the current step.
  static String _wrongPhase(TradePhase p) => switch (p) {
    TradePhase.autarky => 'First, plan how each island lives alone.',
    TradePhase.specialise => 'Now choose how each island specialises.',
    TradePhase.trade => 'Now propose a trade between the islands.',
    TradePhase.review => 'The trade is done: review the results and finish.',
    TradePhase.finished => 'The game is over.',
  };

  @override
  TurnResult<TradeState> applyTurn(TradeState state, TradeAction action, RandomSource rng) {
    final next = state.turn + 1;
    switch (action) {
      case AllocateAction(:final fishHoursA, :final fishHoursB):
        // Production = rate × hours for each island (see Island.produce).
        final madeA = state.a.produce(fishHoursA);
        final madeB = state.b.produce(fishHoursB);
        if (state.phase == TradePhase.autarky) {
          // Living alone, each island eats exactly what it makes: this is the baseline.
          final s = state.copyWith(
            phase: TradePhase.specialise,
            turn: next,
            autarkyHoursA: fishHoursA,
            autarkyHoursB: fishHoursB,
            autarkyA: madeA,
            autarkyB: madeB,
          );
          return TurnResult(state: s, insights: _autarkyInsights(s));
        }
        final s = state.copyWith(
          phase: TradePhase.trade,
          turn: next,
          prodHoursA: fishHoursA,
          prodHoursB: fishHoursB,
          prodA: madeA,
          prodB: madeB,
        );
        return TurnResult(state: s, insights: _specialiseInsights(s));

      case ProposeTradeAction(:final fishFromA, :final coconutsFromB):
        var s = state.copyWith(
          turn: next,
          deal: TradeDeal(fishFromA: fishFromA, coconutsFromB: coconutsFromB),
          tradeTries: state.tradeTries + 1,
        );
        // A good deal, or no tries left → go to Review. Otherwise stay and retry.
        final retry = !s.bothBetterOff && s.triesLeft > 0;
        s = s.copyWith(phase: retry ? TradePhase.trade : TradePhase.review);
        return TurnResult(state: s, insights: _tradeInsights(s, retry));

      case FinishReviewAction():
        return TurnResult(
          state: state.copyWith(phase: TradePhase.finished, turn: next),
        );
    }
  }

  List<Insight> _autarkyInsights(TradeState s) {
    final a = s.a, b = s.b;
    return [
      Insight(
        title: 'Your baseline',
        body:
            'Alone, ${a.name} has ${s.autarkyA} and ${b.name} has ${s.autarkyB}. '
            'After trading, each island must beat this.',
      ),
      Insight(
        title: 'Opportunity cost of 1 fish',
        body:
            'On ${a.name}, 1 fish costs ${formatAmount(a.opportunityCostOfFish)} coconut '
            '(the coconuts it could have picked in that time). '
            'On ${b.name}, 1 fish costs ${formatAmount(b.opportunityCostOfFish)} coconuts.',
        kind: InsightKind.concept,
      ),
      Insight(
        title: 'Absolute vs comparative advantage',
        body:
            '${_better(a, b)} But what matters is what each island gives up: '
            '${_cheapFish(s.rules).name} gives up the least to catch fish, and '
            '${_cheapCoconuts(s.rules).name} gives up the least to pick coconuts.',
        kind: InsightKind.concept,
      ),
    ];
  }

  /// "Big Island is better at both goods." (or a fair note if it isn't).
  static String _better(Island a, Island b) {
    if (a.fishPerHour >= b.fishPerHour && a.coconutsPerHour >= b.coconutsPerHour) {
      return '${a.name} is faster at BOTH goods (absolute advantage).';
    }
    if (b.fishPerHour >= a.fishPerHour && b.coconutsPerHour >= a.coconutsPerHour) {
      return '${b.name} is faster at BOTH goods (absolute advantage).';
    }
    return 'Each island is faster at one of the goods.';
  }

  /// The island with the lower opportunity cost of fish (comparative advantage in fish).
  static Island _cheapFish(TradeRules r) => r.a.opportunityCostOfFish <= r.b.opportunityCostOfFish ? r.a : r.b;

  /// The other island: comparative advantage in coconuts.
  static Island _cheapCoconuts(TradeRules r) => _cheapFish(r) == r.a ? r.b : r.a;

  List<Insight> _specialiseInsights(TradeState s) {
    // Total = both islands added together, before and after specialising.
    final aloneFish = s.autarkyA!.fish + s.autarkyB!.fish;
    final aloneCoconuts = s.autarkyA!.coconuts + s.autarkyB!.coconuts;
    final nowFish = s.prodA!.fish + s.prodB!.fish;
    final nowCoconuts = s.prodA!.coconuts + s.prodB!.coconuts;
    final together = Bundle(fish: nowFish, coconuts: nowCoconuts);
    final grew = together.dominates(Bundle(fish: aloneFish, coconuts: aloneCoconuts));
    final r = s.rules;
    return [
      Insight(
        title: grew ? 'The pie got bigger!' : 'The pie did not grow',
        body:
            'Together the islands now make $nowFish fish and $nowCoconuts coconuts '
            '(alone they made $aloneFish fish and $aloneCoconuts coconuts). '
            '${grew ? 'Specialising made extra to share.' : 'Hint: let ${_cheapFish(r).name} fish more and ${_cheapCoconuts(r).name} pick more coconuts.'}',
        kind: grew ? InsightKind.good : InsightKind.warning,
      ),
      Insight(
        title: 'A fair price',
        body:
            'In the trade, both islands win only if the price is between '
            '${formatAmount(r.lowTerms)} and ${formatAmount(r.highTerms)} coconuts per fish — '
            'between the two opportunity costs.',
        kind: InsightKind.concept,
      ),
    ];
  }

  List<Insight> _tradeInsights(TradeState s, bool retry) {
    final r = s.rules;
    final deal = s.deal!;
    final terms = deal.termsOfTrade;
    final out = <Insight>[
      Insight(
        title: 'Terms of trade',
        body: deal.fishFromA == 0
            ? 'No fish were traded, so there was no price.'
            : '${deal.coconutsFromB} coconuts for ${deal.fishFromA} fish = '
                  '${formatAmount(terms)} coconut per fish. '
                  '${r.isFairPrice(terms) ? 'That is inside' : 'That is outside'} the fair range '
                  '${formatAmount(r.lowTerms)}–${formatAmount(r.highTerms)}.',
        kind: InsightKind.concept,
      ),
      _islandResult(s.a, s.finalA!, s.autarkyA!, s.aBetterOff),
      _islandResult(s.b, s.finalB!, s.autarkyB!, s.bBetterOff),
    ];
    if (s.bothBetterOff) {
      out.add(
        const Insight(
          title: 'Gains from trade',
          body: 'Both islands now have more than they could make alone — trade is not a contest with one loser.',
          kind: InsightKind.good,
        ),
      );
    } else if (retry) {
      out.add(
        Insight(
          title: 'Try again',
          body:
              'Not everyone is better off yet. You have ${s.triesLeft} '
              '${s.triesLeft == 1 ? 'try' : 'tries'} left to change the deal.',
          kind: InsightKind.warning,
        ),
      );
    }
    return out;
  }

  static Insight _islandResult(Island island, Bundle after, Bundle alone, bool better) => Insight(
    title: better ? '${island.name}: better off' : '${island.name}: not better off',
    body: 'Now $after (alone: $alone).',
    kind: better ? InsightKind.good : InsightKind.warning,
  );

  /// Score = total fish gained + total coconuts gained, across both islands.
  ///
  /// Gain = final basket − basket alone. A loss on one island counts as a
  /// minus (it really is worse off), so it cancels out gains elsewhere — but
  /// the final score never goes below 0.
  /// Worked example: A +1 fish +1 coconut, B +7 fish +1 coconut → 10.
  static double score(TradeState s) {
    final fa = s.finalA, fb = s.finalB, aa = s.autarkyA, ab = s.autarkyB;
    if (fa == null || fb == null || aa == null || ab == null) return 0;
    final gained = fa.minus(aa).total + fb.minus(ab).total;
    return math.max(0, gained).toDouble();
  }

  @override
  GameOutcome evaluate(TradeState state) {
    final won = state.bothBetterOff;
    final a = state.a, b = state.b;
    final String summary;
    if (state.finalA == null || state.finalB == null) {
      summary = 'The islands never traded.';
    } else if (won) {
      summary =
          'Both islands are better off! ${a.name}: ${state.finalA} (alone ${state.autarkyA}). '
          '${b.name}: ${state.finalB} (alone ${state.autarkyB}).';
    } else {
      final losers = [if (!state.aBetterOff) a.name, if (!state.bBetterOff) b.name].join(' and ');
      summary = '$losers did not end up better off than living alone.';
    }
    return GameOutcome(
      type: won ? OutcomeType.win : OutcomeType.lose,
      score: score(state),
      summary: summary,
      learningLine:
          'Comparative advantage: each island should make what it gives up the least to make, '
          'then trade at a price between the two opportunity costs. Then both win — even the '
          'island that is worse at everything.',
    );
  }

  /// One frontier chart per island. x = fish, y = coconuts.
  ///
  /// The production possibility frontier (PPF) is the straight line from
  /// "all coconuts" (0, maxCoconuts) to "all fish" (maxFish, 0): every mix
  /// the island can make alone. Dots show the basket alone and after trade —
  /// a dot outside the line means trade gave more than the island could make.
  @override
  List<ChartSeries> charts(List<TradeState> history) {
    if (history.isEmpty) return const [];
    final s = history.last;
    ChartPoint pt(Bundle x) => ChartPoint(x.fish.toDouble(), x.coconuts.toDouble());
    return [
      for (final (island, alone, after) in [(s.a, s.autarkyA, s.finalA), (s.b, s.autarkyB, s.finalB)]) ...[
        ChartSeries(
          id: 'ppf_${island.id}',
          label: 'What ${island.name} can make',
          role: SeriesRole.reference,
          group: '${island.name}: fish (across) vs coconuts (up)',
          points: [ChartPoint(0, island.maxCoconuts.toDouble()), ChartPoint(island.maxFish.toDouble(), 0)],
        ),
        if (alone != null)
          ChartSeries(
            id: 'alone_${island.id}',
            label: 'Alone',
            kind: ChartKind.scatter,
            role: SeriesRole.secondary,
            group: '${island.name}: fish (across) vs coconuts (up)',
            points: [pt(alone)],
          ),
        if (after != null)
          ChartSeries(
            id: 'final_${island.id}',
            label: 'After trade',
            kind: ChartKind.scatter,
            role: SeriesRole.player,
            group: '${island.name}: fish (across) vs coconuts (up)',
            points: [pt(after)],
          ),
      ],
    ];
  }

  /// The "optimized answer" shown after the game (see [TradeReviewer]).
  @override
  PlayReview review(List<TradeState> history) => const TradeReviewer().review(history);

  @override
  Map<String, dynamic> toLog(TradeState s) => {
    'phase': s.phase.name,
    'autarkyA': s.autarkyA?.toJson(),
    'autarkyB': s.autarkyB?.toJson(),
    'prodA': s.prodA?.toJson(),
    'prodB': s.prodB?.toJson(),
    'deal': s.deal?.toJson(),
    'finalA': s.finalA?.toJson(),
    'finalB': s.finalB?.toJson(),
    'tradeTries': s.tradeTries,
  };
}
