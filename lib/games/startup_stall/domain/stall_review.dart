import 'dart:math' as math;

import '../../../core/engine/play_review.dart';
import 'day_conditions.dart';
import 'day_report.dart';
import 'stall_rules.dart';
import 'stall_state.dart';
import 'startup_stall_game.dart';

String _rs(double v) => v < 0 ? '−₹${(-v).round()}' : '₹${v.round()}';

/// The best plan for one day, and what it would have earned.
class BestDay {
  const BestDay({required this.price, required this.quantity, required this.profit});

  final int price;
  final int quantity;
  final double profit;
}

/// The "optimized answer" for Startup Stall.
///
/// For each day we take the SAME weather, exam day and luck the player had,
/// try every price, and make exactly as many cups as customers would come
/// (no waste, nobody turned away). That is the most profit the day allowed.
class StallReviewer {
  const StallReviewer();

  /// How lucky the day was (the "noise", 0.9–1.1).
  ///
  /// The game doesn't save the luck itself, but customers =
  /// round((A − B·P) × weather × exam × noise). So any noise between
  /// (customers − 0.5) ÷ expected and (customers + 0.5) ÷ expected gives the
  /// customers who really came. We pick the one in that range closest to 1
  /// (average luck). When almost nobody was expected, we just use 1.
  static double luckOf(StallRules r, DayReport d) {
    final demand = StartupStallGame.demand(r);
    final expected = demand.baseDemand(d.price) * demand.conditionsMultiplier(d.conditions);
    if (expected < 3) return 1.0;
    final low = (d.customers - 0.5) / expected;
    final high = (d.customers + 0.5) / expected;
    return 1.0.clamp(low, high).clamp(r.noiseMin, r.noiseMax).toDouble();
  }

  /// The best price and cups for one day, with [cash] in the cash box.
  ///
  /// Profit = (P − v) × cups − rent, with cups = customers at that price
  /// (but no more than the cooler holds or the cash can buy).
  static BestDay bestDay(StallRules r, DayConditions c, double luck, double cash) {
    final demand = StartupStallGame.demand(r);
    final v = r.variableCostPerUnit;
    final affordable = v <= 0 ? r.maxQuantity : (cash / v).floor();
    BestDay? best;
    for (var p = r.minPrice; p <= r.maxPrice; p++) {
      final customers = demand.customersWith(p.toDouble(), c, noise: luck);
      final cups = math.max(0, math.min(customers, math.min(r.maxQuantity, affordable)));
      final profit = (p - v) * cups - r.fixedCostPerDay;
      if (best == null || profit > best.profit + 1e-9) best = BestDay(price: p, quantity: cups, profit: profit);
    }
    return best!;
  }

  PlayReview review(List<StallState> history) {
    final end = history.last;
    final r = end.rules;
    final steps = <ReviewStep>[];
    var cash = r.startCash;
    var wasted = 0, missed = 0, wrongForecasts = 0;
    var priceGapTotal = 0.0;

    for (final d in end.reports) {
      final best = bestDay(r, d.conditions, luckOf(r, d), cash);
      cash += best.profit;
      wasted += d.unsold;
      missed += d.missedCustomers;
      if (!d.conditions.forecastWasRight) wrongForecasts++;
      priceGapTotal += (d.price - best.price).abs();

      final c = d.conditions;
      final weather = c.forecastWasRight ? c.weather.label : '${c.weather.label} (forecast said ${c.forecast.label})';
      steps.add(
        ReviewStep(
          label: 'Day ${d.day}',
          yourMove: '${_rs(d.price)} × ${d.quantity} cups → profit ${_rs(d.profit)}',
          bestMove: '${_rs(best.price.toDouble())} × ${best.quantity} cups → profit ${_rs(best.profit)}',
          note: [
            weather,
            if (c.examDay) 'exam day',
            if (d.unsold > 0) '${d.unsold} cups wasted',
            if (d.missedCustomers > 0) '${d.missedCustomers} customers turned away',
          ].join(' · '),
          matchedBest: d.profit >= best.profit - 0.5,
        ),
      );
    }

    // If the stall went bankrupt early, the best plan keeps going on ordinary
    // days (normal weather, no exams, average luck) — we don't know the real ones.
    final normalDay = const DayConditions(weather: Weather.normal, examDay: false, forecast: Weather.normal);
    for (var day = end.reports.length + 1; day <= r.days; day++) {
      final best = bestDay(r, normalDay, 1.0, cash);
      cash += best.profit;
      steps.add(
        ReviewStep(
          label: 'Day $day',
          yourMove: 'Stall closed (bankrupt)',
          bestMove: '${_rs(best.price.toDouble())} × ${best.quantity} cups → profit ${_rs(best.profit)}',
          note: 'An ordinary day (we assume normal weather and average luck).',
        ),
      );
    }

    final days = end.reports.length;
    final bestProfit = cash - r.startCash;
    final idealPrice = StartupStallGame.demand(r).bestPrice(r.variableCostPerUnit);
    final avgPriceGap = days == 0 ? 0.0 : priceGapTotal / days;

    final tips = <String>[
      if (end.status == StallStatus.bankrupt)
        'You went bankrupt on day ${end.day}. Keep at least two days of rent (${_rs(r.dangerCash)}) in the '
            'cash box, so one bad day can\'t close the stall.',
      if (avgPriceGap >= 3)
        'Your price was on average ${_rs(avgPriceGap)} away from the best price (about ${_rs(idealPrice)}). '
            'Too cheap earns little per cup; too dear scares customers away.',
      if (wasted > 0)
        'You threw away $wasted cups (${_rs(wasted * r.variableCostPerUnit)} of ingredients). Make about as many '
            'cups as the forecast says customers will come.',
      if (missed > 0) '$missed customers wanted lemonade but you had run out. On sunny days make more cups.',
      if (wrongForecasts > 0)
        'The forecast was wrong on $wrongForecasts day${wrongForecasts == 1 ? '' : 's'}. When unsure, make a '
            'few cups less: a wasted cup costs ${_rs(r.variableCostPerUnit)}, a missed sale only loses the margin.',
    ];
    if (tips.isEmpty) tips.add('Great planning! Your prices and cups were close to the best every day.');

    return PlayReview(
      gameId: StartupStallGame.id,
      scoreUnit: ScoreUnit.rupees,
      yourScore: end.totalProfit,
      bestScore: bestProfit,
      howBestWasFound:
          'For every day we used the same weather, exam day and luck you had, tried every price from '
          '${_rs(r.minPrice.toDouble())} to ${_rs(r.maxPrice.toDouble())}, and made exactly as many cups as '
          'customers came. It is the most profit those days allowed.',
      bestPlan:
          'Charge about ${_rs(idealPrice)} a cup every day — the top of the profit hill (P − v) × (A − B·P) — '
          'and make as many cups as customers come. Total profit: ${_rs(bestProfit)}.',
      steps: steps,
      tips: tips,
      // The lesson matches the player's biggest mistake, checked in order of
      // how much it cost them.
      lesson: end.status == StallStatus.bankrupt
          ? 'Fixed costs: rent must be paid every day, even on a day with no customers. A business needs '
                'enough cash saved to survive bad days until sales pass break-even again.'
          : avgPriceGap >= 3
          ? 'Price trade-off: a higher price earns more per cup but brings fewer customers (the law of '
                'demand). The best price is at the top of the profit hill, not at either end.'
          : wasted > 0 && wasted >= missed
          ? 'Variable costs: every cup you make costs ${_rs(r.variableCostPerUnit)}, sold or not. Unsold cups '
                'turn into pure loss, so match how many you make to how many will buy.'
          : missed > 0
          ? 'Lost sales: a customer turned away is profit you could have had. Making a few more cups on '
                'busy days costs little compared with the margin on each sale.'
          : 'Profit = revenue − total cost. Rent is a fixed cost you pay anyway; every cup you make adds a '
                'variable cost, sold or not. Sell enough cups to pass break-even, and don\'t make cups nobody buys.',
    );
  }
}
