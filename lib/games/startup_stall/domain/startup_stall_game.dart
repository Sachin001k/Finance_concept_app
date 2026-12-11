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
import 'cost_model.dart';
import 'day_conditions.dart';
import 'day_report.dart';
import 'stall_action.dart';
import 'stall_demand.dart';
import 'stall_rules.dart';
import 'stall_state.dart';
import 'stall_review.dart';

/// Money as the player sees it: ₹ and no decimals (e.g. ₹360, −₹40).
/// (The app's `formatRupees` lives in a Flutter file, which domain code
/// may not import, so this is a small copy for insight sentences.)
String _rs(double v) => v < 0 ? '−₹${(-v).round()}' : '₹${v.round()}';

/// Game 3 — Startup Stall: run a lemonade stall for 15 days.
///
/// Teaches **costs** (fixed rent vs variable ingredients), **profit**
/// (revenue − total cost) and **break-even** (how many cups pay the rent).
class StartupStallGame extends EconGame<StallState, StallAction> {
  const StartupStallGame();

  static const String id = 'startup_stall';

  @override
  GameInfo get info => const GameInfo(
    id: id,
    title: 'Startup Stall',
    pitch: 'Run a lemonade stall for 15 days. Pick your price, beat the rent, and grow your cash.',
    econConcept: 'Costs, profit & break-even',
    mathConcept: 'Linear equations & rounding up',
    engConcept: 'Planning under uncertainty',
    difficulty: 2,
    iconName: 'stall',
  );

  /// Rent and ingredients for these rules.
  static CostModel costs(StallRules r) => CostModel(fixed: r.fixedCostPerDay, variablePerUnit: r.variableCostPerUnit);

  /// The demand line for these rules.
  static StallDemand demand(StallRules r) => StallDemand.fromRules(r);

  @override
  StallState initialState(GameConfig config, RandomSource rng) {
    final rules = StallRules.fromConfig(config);
    return StallState(rules: rules, day: 1, cash: rules.startCash, next: drawConditions(rules, rng));
  }

  /// Rolls the dice for one day: the real weather, exam day, and the forecast.
  ///
  /// Always uses exactly four random numbers, so a replay with the same seed
  /// gives the same game.
  static DayConditions drawConditions(StallRules r, RandomSource rng) {
    final weather = _pickWeather(r, rng.nextDouble());
    final exam = rng.chance(r.examProbability);
    // The forecast is right with probability = forecastAccuracy.
    final right = rng.chance(r.forecastAccuracy);
    // If it's wrong, it names one of the other two kinds of weather (50/50).
    final others = Weather.values.where((w) => w != weather).toList();
    final wrong = rng.chance(0.5) ? others.first : others.last;
    return DayConditions(weather: weather, examDay: exam, forecast: right ? weather : wrong);
  }

  /// Turns a roll (0 to 1) into weather using the probability table.
  /// E.g. with 0.4 / 0.4 / 0.2: below 0.4 = sunny, below 0.8 = normal, else rainy.
  /// (Divided by the total in case the JSON numbers don't add up to exactly 1.)
  static Weather _pickWeather(StallRules r, double roll) {
    final total = Weather.values.fold(0.0, (sum, w) => sum + r.weatherProbability(w));
    if (total <= 0) return Weather.normal;
    var cumulative = 0.0;
    for (final w in Weather.values) {
      cumulative += r.weatherProbability(w) / total;
      if (roll < cumulative) return w;
    }
    return Weather.values.last;
  }

  /// The most cups you can make: limited by the cooler size and by cash
  /// (you must pay for ingredients up front: v × q ≤ cash).
  static int maxAffordableQuantity(StallState s) {
    final v = s.rules.variableCostPerUnit;
    final byCash = v <= 0 ? s.rules.maxQuantity : (s.cash / v).floor();
    return byCash.clamp(0, s.rules.maxQuantity);
  }

  @override
  ValidationResult validate(StallState state, StallAction action) {
    switch (action) {
      case DailyPlanAction(:final price, :final quantity):
        final r = state.rules;
        if (price < r.minPrice || price > r.maxPrice) {
          return ValidationResult.invalid('Pick a price from ₹${r.minPrice} to ₹${r.maxPrice}.');
        }
        if (quantity < 0) {
          return const ValidationResult.invalid('You cannot make a negative number of cups.');
        }
        if (quantity > r.maxQuantity) {
          return ValidationResult.invalid('Your cooler holds at most ${r.maxQuantity} cups.');
        }
        final ingredients = costs(r).ingredientCost(quantity);
        if (ingredients > state.cash) {
          return ValidationResult.invalid(
            'Ingredients for $quantity cups cost ${_rs(ingredients)}, but you only have ${_rs(state.cash)}. '
            'You can make at most ${maxAffordableQuantity(state)} cups.',
          );
        }
        return const ValidationResult.ok();
    }
  }

  /// Works out one day's numbers for a plan, given the conditions and luck.
  ///
  /// Used for the real day (in [applyTurn]) and by the play screen to preview
  /// "what if the forecast is right?" (with [weather] = the forecast and noise 1.0).
  static DayReport planDay(
    StallState s,
    DailyPlanAction plan, {
    required DayConditions conditions,
    required double noise,
    Weather? weather,
  }) {
    final r = s.rules;
    final cost = costs(r);
    final customers = demand(r).customersWith(plan.price, conditions, noise: noise, weather: weather);
    // You can't sell more cups than you made, or more than people want.
    final sold = customers < plan.quantity ? customers : plan.quantity;
    // Cups made but not sold are thrown away at the end of the day.
    final unsold = plan.quantity - sold;
    // Revenue = price × cups sold.
    final revenue = plan.price * sold;
    // Total cost = rent + ingredients for every cup MADE (even wasted ones).
    final totalCost = cost.totalCost(plan.quantity);
    // Profit = revenue − total cost.
    final profit = revenue - totalCost;
    return DayReport(
      day: s.day,
      price: plan.price,
      quantity: plan.quantity,
      conditions: weather == null ? conditions : conditions.copyWith(weather: weather),
      customers: customers,
      sold: sold,
      unsold: unsold,
      revenue: revenue,
      cost: totalCost,
      profit: profit,
      breakEvenQty: cost.breakEvenQty(plan.price),
      // Cash after the day = cash before + profit.
      cashAfter: s.cash + profit,
    );
  }

  /// Preview for the play screen: the day's result IF the forecast is right
  /// and luck is average (noise 1.0).
  static DayReport previewIfForecastRight(StallState s, DailyPlanAction plan) =>
      planDay(s, plan, conditions: s.next, noise: 1.0, weather: s.next.forecast);

  @override
  TurnResult<StallState> applyTurn(StallState state, StallAction action, RandomSource rng) {
    final plan = switch (action) {
      DailyPlanAction() => action,
    };
    final r = state.rules;

    // (1–2) The forecast was shown and the player chose a plan.
    // (3) Reveal the real conditions and roll today's luck.
    final today = state.next;
    final noise = rng.uniform(r.noiseMin, r.noiseMax);

    // (4) Compute the day's report. (5) cash += profit.
    final report = planDay(state, plan, conditions: today, noise: noise);
    final cash = report.cashAfter;

    // (6) Can't afford tomorrow's rent → bankrupt. Last day → the game ends:
    // win only if you finish with more cash than you started with.
    final bankrupt = cash < r.fixedCostPerDay;
    final lastDay = state.day >= r.days;
    final status = bankrupt
        ? StallStatus.bankrupt
        : lastDay
        ? (cash > r.startCash ? StallStatus.won : StallStatus.noProfit)
        : StallStatus.playing;

    // Roll tomorrow's conditions now, so the screen can show the forecast
    // before the next decision.
    final next = status == StallStatus.playing ? drawConditions(r, rng) : today;

    final s = state.copyWith(
      day: status == StallStatus.playing ? state.day + 1 : state.day,
      cash: cash,
      next: next,
      status: status,
      reports: [...state.reports, report],
    );

    return TurnResult(state: s, events: _events(r, today), insights: _insights(r, report, s));
  }

  /// The "reveal" cards for the result sheet: real weather vs the forecast,
  /// and exam day if there was one.
  List<GameEvent> _events(StallRules r, DayConditions c) {
    final pct = ((r.weatherMultiplier(c.weather) - 1) * 100).round();
    final effect = pct == 0
        ? 'A normal number of customers came.'
        : pct > 0
        ? 'About $pct% more customers came out.'
        : 'About ${-pct}% fewer customers came out.';
    return [
      GameEvent(
        id: 'weather_${c.weather.name}',
        title: c.forecastWasRight
            ? 'It was ${c.weather.label} — the forecast was right'
            : 'It was ${c.weather.label}, but the forecast said ${c.forecast.label}!',
        description: effect,
        probability: r.weatherProbability(c.weather),
      ),
      if (c.examDay)
        GameEvent(
          id: 'exam_day',
          title: 'Exam day',
          description: 'Students were busy studying: about ${((1 - r.examMultiplier) * 100).round()}% fewer customers.',
          probability: r.examProbability,
        ),
    ];
  }

  List<Insight> _insights(StallRules r, DayReport d, StallState s) {
    final out = <Insight>[];

    // The day in numbers.
    out.add(
      Insight(
        title: d.profit >= 0 ? 'Profit: ${_rs(d.profit)}' : 'Loss: ${_rs(d.profit)}',
        body:
            '${d.customers} customers came and you sold ${d.sold} of your ${d.quantity} cups. '
            'Revenue ${_rs(d.revenue)} − total cost ${_rs(d.cost)} '
            '(rent ${_rs(r.fixedCostPerDay)} + ingredients ${_rs(d.cost - r.fixedCostPerDay)}) = ${_rs(d.profit)}.',
        kind: d.profit >= 0 ? InsightKind.good : InsightKind.warning,
      ),
    );

    // Break-even: the key idea of this game.
    final be = d.breakEvenQty;
    final margin = d.price - r.variableCostPerUnit;
    if (be == null) {
      out.add(
        Insight(
          title: 'Break-even: never',
          body:
              'At ${_rs(d.price)} a cup you earn nothing above the ${_rs(r.variableCostPerUnit)} of ingredients, '
              'so no number of cups can ever pay the rent. Price above ${_rs(r.variableCostPerUnit)}!',
          kind: InsightKind.concept,
        ),
      );
    } else if (d.sold >= be) {
      out.add(
        Insight(
          title: 'Break-even',
          body:
              'Each cup earned ${_rs(margin)} after ingredients. You needed to sell $be cups just to cover rent. '
              'You sold ${d.sold}, so ${d.sold - be} cups made profit.',
          kind: InsightKind.concept,
        ),
      );
    } else {
      out.add(
        Insight(
          title: 'Break-even',
          body:
              'Each cup earned ${_rs(margin)} after ingredients. You needed to sell $be cups just to cover rent, '
              'but you sold only ${d.sold}.',
          kind: InsightKind.concept,
        ),
      );
    }

    // Too many or too few cups?
    if (d.unsold > 0) {
      out.add(
        Insight(
          title: '${d.unsold} cups wasted',
          body:
              'Leftover lemonade is thrown away: that was ${_rs(d.unsold * r.variableCostPerUnit)} of ingredients '
              'for nothing. Making fewer cups lowers your variable cost.',
          kind: InsightKind.warning,
        ),
      );
    } else if (d.missedCustomers > 0) {
      out.add(
        Insight(
          title: 'Sold out!',
          body: '${d.missedCustomers} customers left without a cup. Each could have earned you ${_rs(margin)} more.',
          kind: margin > 0 ? InsightKind.info : InsightKind.good,
        ),
      );
    }

    // Price hint, based on the most profitable price (≈ ₹34 with defaults).
    final best = demand(r).bestPrice(r.variableCostPerUnit);
    if (d.price < best - r.priceHintTolerance) {
      out.add(
        const Insight(
          title: 'Price a bit low?',
          body:
              'Lots of customers, but each cup earns very little. A higher price earns more per cup '
              'even though fewer people buy.',
        ),
      );
    } else if (d.price > best + r.priceHintTolerance) {
      out.add(
        const Insight(
          title: 'Price a bit high?',
          body: 'Each cup earns a lot, but many customers walked away. A lower price would bring more of them back.',
        ),
      );
    }

    // Danger warning for tomorrow.
    if (s.status == StallStatus.playing && s.cash < r.dangerCash) {
      out.add(
        Insight(
          title: 'Careful: cash is low',
          body:
              'You have ${_rs(s.cash)}. If your cash drops below the ${_rs(r.fixedCostPerDay)} rent, '
              'the stall goes bankrupt.',
          kind: InsightKind.warning,
        ),
      );
    }
    return out;
  }

  /// Score = final cash − start cash (your total profit; negative if you lost money).
  static double score(StallState s) => s.cash - s.rules.startCash;

  @override
  GameOutcome evaluate(StallState state) {
    final r = state.rules;
    final summary = switch (state.status) {
      StallStatus.won =>
        'You ran the stall for all ${r.days} days and grew ${_rs(r.startCash)} into ${_rs(state.cash)} — '
            'a profit of ${_rs(score(state))}!',
      StallStatus.noProfit =>
        'You survived all ${r.days} days, but finished with ${_rs(state.cash)} — not more than the '
            '${_rs(r.startCash)} you started with.',
      StallStatus.bankrupt =>
        'On day ${state.day} your cash fell to ${_rs(state.cash)}, less than the ${_rs(r.fixedCostPerDay)} rent. '
            'The stall went bankrupt.',
      StallStatus.playing => 'The stall is still open.',
    };
    return GameOutcome(
      type: state.status == StallStatus.won ? OutcomeType.win : OutcomeType.lose,
      score: score(state),
      summary: summary,
      learningLine:
          'Profit = revenue − total cost. Rent is a fixed cost you pay every day, so you must sell '
          'enough cups (the break-even quantity) before you earn any profit at all.',
    );
  }

  @override
  List<ChartSeries> charts(List<StallState> history) {
    final last = history.isEmpty ? null : history.last;
    final reports = last?.reports ?? const <DayReport>[];
    final start = last?.rules.startCash ?? const StallRules().startCash;
    return [
      // Cash at the end of each day (day 0 = start), with the start cash as the target to beat.
      ChartSeries(
        id: 'cash',
        label: 'Cash (₹)',
        role: SeriesRole.player,
        group: 'Cash by day',
        points: [ChartPoint(0, start), for (final d in reports) ChartPoint(d.day.toDouble(), d.cashAfter)],
      ),
      ChartSeries(
        id: 'start_cash',
        label: 'Start cash',
        role: SeriesRole.target,
        group: 'Cash by day',
        points: [ChartPoint(0, start), ChartPoint(reports.isEmpty ? 1 : reports.last.day.toDouble(), start)],
      ),
      // Revenue vs total cost each day. (Lines, not bars: the shared bar chart
      // stacks its series, which would add revenue and cost together.)
      ChartSeries(
        id: 'revenue',
        label: 'Revenue',
        group: 'Revenue vs total cost (₹)',
        points: [for (final d in reports) ChartPoint(d.day.toDouble(), d.revenue)],
      ),
      ChartSeries(
        id: 'total_cost',
        label: 'Total cost',
        role: SeriesRole.secondary,
        group: 'Revenue vs total cost (₹)',
        points: [for (final d in reports) ChartPoint(d.day.toDouble(), d.cost)],
      ),
    ];
  }

  /// The "optimized answer" shown after the game (see [StallReviewer]).
  @override
  PlayReview review(List<StallState> history) => const StallReviewer().review(history);

  @override
  Map<String, dynamic> toLog(StallState s) => {
    if (s.reports.isNotEmpty) ...s.reports.last.toJson(),
    'cash': s.cash,
    'status': s.status.name,
    'nextForecast': s.next.forecast.name,
    'nextExamDay': s.next.examDay,
  };
}
