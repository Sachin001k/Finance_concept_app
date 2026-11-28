import 'dart:math' as math;

import '../../../core/random/random_source.dart';
import 'day_conditions.dart';
import 'stall_rules.dart';

/// How many customers come to the stall at a given price on a given day.
///
/// Economics idea: the **law of demand** — the higher the price, the fewer
/// people want to buy. Weather and exams shift the whole demand up or down.
class StallDemand {
  const StallDemand({required this.a, required this.b, required this.rules});

  /// Builds the demand from the game's numbers.
  factory StallDemand.fromRules(StallRules r) => StallDemand(a: r.demandA, b: r.demandB, rules: r);

  /// Customers if the price were ₹0.
  final double a;

  /// Customers lost for every extra ₹1 of price.
  final double b;

  /// Where the weather and exam multipliers come from.
  final StallRules rules;

  /// Demand line: A − B × P, never below 0 (you can't have negative customers).
  /// This is a normal day with no weather effect and no luck.
  double baseDemand(double price) => math.max(0, a - b * price);

  /// How much today's conditions multiply demand: weather × exam.
  /// Sunny days bring more people out; rain and exams keep them away.
  double conditionsMultiplier(DayConditions c, {Weather? weather}) =>
      rules.weatherMultiplier(weather ?? c.weather) * (c.examDay ? rules.examMultiplier : 1.0);

  /// Customers N = max(0, round((A − B·P) × weatherMult × examMult × noise)).
  ///
  /// Rounding note: Dart's `round()` rounds halves AWAY from zero, so 27.5
  /// becomes 28 (DESIGN.md §7.3 test (b), PLAN.md §3 fix 4).
  ///
  /// Pass [weather] to use a different weather from the real one — the play
  /// screen uses this with the forecast to preview the day.
  int customersWith(double price, DayConditions c, {required double noise, Weather? weather}) {
    final n = (a - b * price) * conditionsMultiplier(c, weather: weather) * noise;
    return math.max(0, n.round());
  }

  /// Customers on a real day: luck ("noise") is a random number between
  /// noiseMin and noiseMax (0.9 – 1.1 = up to 10% more or fewer people).
  int customers(double price, DayConditions c, RandomSource r) =>
      customersWith(price, c, noise: r.uniform(rules.noiseMin, rules.noiseMax));

  /// The price that makes the most profit per day: P = (A + B·v) / (2B).
  ///
  /// Why: profit from cups (ignoring rent) is (P − v) × (A − B·P). Raising the
  /// price earns more per cup but loses customers; this formula is the top
  /// of that hill. With the defaults it is (80 + 1.5·15) / 3 ≈ ₹34.
  /// Rent and the weather don't change it: rent is paid whatever the price,
  /// and weather scales every price's profit by the same amount.
  double bestPrice(double variableCost) => (a + b * variableCost) / (2 * b);
}
