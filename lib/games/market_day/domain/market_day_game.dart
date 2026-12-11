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
import '../../../core/events/game_event.dart';
import '../../../core/random/random_source.dart';
import 'market_action.dart';
import 'market_rules.dart';
import 'market_shock.dart';
import 'market_state.dart';
import 'market_review.dart';

/// Game 2 — Market Day: set the fruit price each round so that what buyers
/// want matches what sellers bring.
///
/// Teaches **supply and demand** and **equilibrium**: too high a price leaves
/// fruit unsold (surplus), too low leaves buyers empty-handed (shortage).
/// News events (shocks) move the lines, and the balance price moves with them.
class MarketDayGame extends EconGame<MarketState, MarketAction> {
  const MarketDayGame();

  static const String id = 'market_day';

  @override
  GameInfo get info => const GameInfo(
    id: id,
    title: 'Market Day',
    pitch: 'Run the fruit market: find the price where buyers and sellers agree.',
    econConcept: 'Supply, demand & equilibrium',
    mathConcept: 'Straight lines & solving equations',
    engConcept: 'Balancing two forces',
    difficulty: 2,
    iconName: 'market',
  );

  @override
  MarketState initialState(GameConfig config, RandomSource rng) {
    final rules = MarketRules.fromConfig(config);
    final start = MarketState(rules: rules, round: 1, market: rules.startCurves);
    // Normally shocks start in round 3, but if the config says round 1, the
    // first round can open with news too.
    final shock = drawShock(rules, const [], 1, rng);
    return shock == null ? start : _withShock(start, shock);
  }

  @override
  ValidationResult validate(MarketState state, MarketAction action) {
    switch (action) {
      case SetPriceAction():
        final r = state.rules;
        if (state.isOver) {
          return const ValidationResult.invalid('The market has closed for this game.');
        }
        if (action.price < r.minPrice || action.price > r.maxPrice) {
          return ValidationResult.invalid('Pick a price between ₹${r.minPrice} and ₹${r.maxPrice}.');
        }
        return const ValidationResult.ok();
    }
  }

  /// Balance score = 100 × (1 − |Qd − Qs| / max(Qd, Qs, 1)), kept between 0 and 100.
  ///
  /// Economics: the gap between buyers and sellers, compared with the bigger
  /// side. No gap → 100 (perfect equilibrium). If one side is double the
  /// other, half of it is wasted or missing → 50.
  /// (The "1" stops us dividing by zero when nobody wants or brings anything.)
  static double balanceScore(double qd, double qs) {
    final gap = (qd - qs).abs();
    final biggerSide = math.max(math.max(qd, qs), 1.0);
    return (100 * (1 - gap / biggerSide)).clamp(0.0, 100.0);
  }

  /// Works out what would happen at [price] in this round's market.
  /// Used by [applyTurn] and by the play screen's live preview.
  static RoundResult playRound(MarketState s, int price) {
    final m = s.market;
    final p = price.toDouble();
    final qd = m.quantityDemanded(p);
    final qs = m.quantitySupplied(p);
    return RoundResult(
      round: s.round,
      price: price,
      quantityDemanded: qd,
      quantitySupplied: qs,
      // Traded = min(Qd, Qs): a sale needs both a buyer AND a seller.
      traded: math.min(qd, qs),
      // Shortage = max(0, Qd − Qs): buyers who found no fruit left.
      shortage: math.max(0, qd - qs),
      // Surplus = max(0, Qs − Qd): fruit nobody bought.
      surplus: math.max(0, qs - qd),
      balance: balanceScore(qd, qs),
      equilibriumPrice: m.equilibriumPrice,
      equilibriumQuantity: m.equilibriumQuantity,
    );
  }

  /// Decides whether a shock hits at the start of [forRound], and which one.
  ///
  /// No shocks before `shockStartRound` or after the last round. Each shock
  /// can happen only once per game. When a shock does happen, it is picked
  /// using the shocks' weights (all equal by default).
  static MarketShock? drawShock(MarketRules r, List<MarketShock> soFar, int forRound, RandomSource rng) {
    if (forRound < r.shockStartRound || forRound > r.rounds) return null;
    // Always roll once, so the dice sequence stays the same for replays.
    final happens = rng.chance(r.shockProbability);
    final available = [
      for (final s in r.shocks)
        if (s.weight > 0 && !soFar.any((done) => done.id == s.id)) s,
    ];
    if (!happens || available.isEmpty) return null;

    // Weighted pick: imagine each shock owns a slice of a ruler as long as
    // its weight, then drop a pin at a random point on the ruler.
    final total = available.fold(0.0, (sum, s) => sum + s.weight);
    var pin = rng.nextDouble() * total;
    for (final s in available) {
      if (pin < s.weight) return s;
      pin -= s.weight;
    }
    return available.last;
  }

  /// The state with [shock] applied: the lines move and stay moved.
  static MarketState _withShock(MarketState s, MarketShock shock) => s.copyWith(
    market: shock.applyTo(s.market),
    shocksSoFar: [...s.shocksSoFar, shock],
    newShock: shock,
    previousMarket: s.market,
  );

  @override
  TurnResult<MarketState> applyTurn(MarketState state, MarketAction action, RandomSource rng) {
    final a = switch (action) {
      SetPriceAction() => action,
    };
    final r = state.rules;

    // (1) Any shock for this round was already applied and announced
    //     (it is in state.market). (2) The player chose a price: a.price.
    // (3) Compute buyers, sellers, sales and the balance score.
    final result = playRound(state, a.price);
    final results = [...state.results, result];

    // (4) Next round. Today's news is now old news.
    var s = state.copyWith(round: state.round + 1, results: results, clearNews: true);

    // Draw the shock for the NEXT round now (PLAN.md §3 fix 2), so the
    // screen can announce it before the player picks the next price.
    final shock = s.isOver ? null : drawShock(r, state.shocksSoFar, s.round, rng);
    if (shock != null) s = _withShock(s, shock);

    final events = [
      if (shock != null)
        GameEvent(
          id: shock.id,
          title: 'News for round ${s.round}: ${shock.title}',
          description: shock.description,
          probability: r.shockProbability,
        ),
    ];

    return TurnResult(state: s, events: events, insights: _insights(result, s, shock));
  }

  static String _rupees(double p) => '₹${p.round()}';
  static String _kg(double q) => '${q.round()} kg';

  List<Insight> _insights(RoundResult x, MarketState s, MarketShock? shock) {
    final out = <Insight>[];
    final wanted = _kg(x.quantityDemanded);
    final brought = _kg(x.quantitySupplied);

    if (x.shortage <= 0 && x.surplus <= 0) {
      out.add(
        Insight(
          title: 'Perfect balance!',
          body:
              'At ₹${x.price} buyers wanted $wanted and sellers brought $brought. '
              'That is the equilibrium price.',
          kind: InsightKind.good,
        ),
      );
    } else if (x.surplus > 0) {
      out.add(
        Insight(
          title: 'Surplus: sellers brought more than buyers wanted',
          body:
              'At ₹${x.price} buyers wanted $wanted but sellers brought $brought, '
              'so ${_kg(x.surplus)} went unsold. Try a lower price.',
          kind: x.balance >= 90 ? InsightKind.good : InsightKind.warning,
        ),
      );
    } else {
      out.add(
        Insight(
          title: 'Shortage: buyers left empty-handed',
          body:
              'At ₹${x.price} buyers wanted $wanted but sellers brought only $brought, '
              'so ${_kg(x.shortage)} of orders went unfilled. Try a higher price.',
          kind: x.balance >= 90 ? InsightKind.good : InsightKind.warning,
        ),
      );
    }

    out.add(
      Insight(
        title: 'Balance score: ${x.balance.toStringAsFixed(1)}',
        body:
            'This round the lines crossed at ${_rupees(x.equilibriumPrice)} '
            '(${_kg(x.equilibriumQuantity)}). Your average so far is '
            '${s.averageBalance.toStringAsFixed(1)} — you need '
            '${s.rules.winAvgBalance.toStringAsFixed(0)} to win.',
      ),
    );

    if (shock != null) out.add(_shockInsight(shock, s));
    return out;
  }

  /// "Demand shifted right — the equilibrium price rose from ₹30 to ₹40."
  /// On Hard (equilibrium hidden) only the direction is given.
  Insight _shockInsight(MarketShock shock, MarketState s) {
    final before = s.previousMarket!.equilibriumPrice;
    final after = s.market.equilibriumPrice;
    final line = shock.movesDemand ? 'Demand' : 'Supply';
    // A bigger a (or c) moves the line right: more kilos at every price.
    final grows = shock.movesDemand ? shock.demandA >= 0 : shock.supplyC >= 0;
    final side = grows ? 'right' : 'left';
    final rises = after >= before;
    final body = s.rules.showCurves
        ? '$line shifted $side — the equilibrium price ${rises ? 'rose' : 'fell'} '
              'from ${_rupees(before)} to ${_rupees(after)}.'
        : '$line shifted $side — so the equilibrium price will ${rises ? 'rise' : 'fall'}. '
              'Can you find it?';
    return Insight(title: shock.title, body: body, kind: InsightKind.concept);
  }

  /// Win if the average balance reaches the target (80 by default).
  static bool hasWon(MarketState s) => s.averageBalance >= s.rules.winAvgBalance;

  @override
  GameOutcome evaluate(MarketState state) {
    final won = hasWon(state);
    final avg = state.averageBalance.toStringAsFixed(1);
    final target = state.rules.winAvgBalance.toStringAsFixed(0);
    return GameOutcome(
      type: won ? OutcomeType.win : OutcomeType.lose,
      // Score = average balance (0–100).
      score: state.averageBalance,
      summary: won
          ? 'Market master! Your prices kept buyers and sellers balanced: average $avg out of 100.'
          : 'Your average balance was $avg — you needed $target to win.',
      learningLine:
          'Above the equilibrium price sellers bring more than buyers want (surplus); '
          'below it buyers want more than sellers bring (shortage). '
          'When news shifts demand or supply, the equilibrium price moves too.',
    );
  }

  @override
  List<ChartSeries> charts(List<MarketState> history) {
    final results = history.isEmpty ? const <RoundResult>[] : history.last.results;
    return [
      // Lines: the price you chose vs the balance price, round by round.
      ChartSeries(
        id: 'price',
        label: 'Your price',
        role: SeriesRole.player,
        group: 'Your price vs equilibrium price',
        points: [for (final x in results) ChartPoint(x.round.toDouble(), x.price.toDouble())],
      ),
      ChartSeries(
        id: 'equilibrium',
        label: 'Equilibrium price',
        role: SeriesRole.target,
        group: 'Your price vs equilibrium price',
        points: [for (final x in results) ChartPoint(x.round.toDouble(), x.equilibriumPrice)],
      ),
      // Bars: balance score each round.
      ChartSeries(
        id: 'balance',
        label: 'Balance score',
        kind: ChartKind.bar,
        group: 'Balance score by round',
        points: [for (final x in results) ChartPoint(x.round.toDouble(), x.balance)],
      ),
    ];
  }

  /// The "optimized answer" shown after the game (see [MarketReviewer]).
  @override
  PlayReview review(List<MarketState> history) => const MarketReviewer().review(history);

  @override
  Map<String, dynamic> toLog(MarketState s) {
    final last = s.results.isEmpty ? null : s.results.last;
    return {
      'round': last?.round ?? 0,
      'price': last?.price,
      'qd': last?.quantityDemanded,
      'qs': last?.quantitySupplied,
      'traded': last?.traded,
      'balance': last?.balance,
      'equilibriumPrice': last?.equilibriumPrice,
      'averageBalance': s.averageBalance,
      'nextMarket': s.market.toJson(),
      'newShock': s.newShock?.id,
      'shocks': [for (final x in s.shocksSoFar) x.id],
    };
  }
}
