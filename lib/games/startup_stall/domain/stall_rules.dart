import '../../../core/engine/game_config.dart';
import 'day_conditions.dart';

/// All the numbers that make Startup Stall easy or hard (DESIGN.md §7.3).
///
/// They come from `assets/config/startup_stall.json`. The values after
/// `fallback:` are the defaults used if the JSON is missing a number.
class StallRules {
  const StallRules({
    this.startCash = 500,
    this.days = 15,
    this.fixedCostPerDay = 200,
    this.variableCostPerUnit = 15,
    this.demandA = 80,
    this.demandB = 1.5,
    this.minPrice = 5,
    this.maxPrice = 60,
    this.maxQuantity = 120,
    this.startPrice = 30,
    this.startQuantity = 25,
    this.sunnyMultiplier = 1.2,
    this.sunnyProbability = 0.4,
    this.normalMultiplier = 1.0,
    this.normalProbability = 0.4,
    this.rainyMultiplier = 0.6,
    this.rainyProbability = 0.2,
    this.examMultiplier = 0.7,
    this.examProbability = 0.15,
    this.forecastAccuracy = 0.8,
    this.noiseMin = 0.9,
    this.noiseMax = 1.1,
    this.priceHintTolerance = 5,
    this.dangerRentMultiple = 2,
  });

  factory StallRules.fromConfig(GameConfig c) => StallRules(
    startCash: c.number('startCash', fallback: 500),
    days: c.integer('days', fallback: 15),
    fixedCostPerDay: c.number('fixedCostPerDay', fallback: 200),
    variableCostPerUnit: c.number('variableCostPerUnit', fallback: 15),
    demandA: c.number('demandA', fallback: 80),
    demandB: c.number('demandB', fallback: 1.5),
    minPrice: c.integer('minPrice', fallback: 5),
    maxPrice: c.integer('maxPrice', fallback: 60),
    maxQuantity: c.integer('maxQuantity', fallback: 120),
    startPrice: c.integer('startPrice', fallback: 30),
    startQuantity: c.integer('startQuantity', fallback: 25),
    sunnyMultiplier: c.number('weather.sunny.multiplier', fallback: 1.2),
    sunnyProbability: c.number('weather.sunny.probability', fallback: 0.4),
    normalMultiplier: c.number('weather.normal.multiplier', fallback: 1.0),
    normalProbability: c.number('weather.normal.probability', fallback: 0.4),
    rainyMultiplier: c.number('weather.rainy.multiplier', fallback: 0.6),
    rainyProbability: c.number('weather.rainy.probability', fallback: 0.2),
    examMultiplier: c.number('examDay.multiplier', fallback: 0.7),
    examProbability: c.number('examDay.probability', fallback: 0.15),
    forecastAccuracy: c.number('forecastAccuracy', fallback: 0.8),
    noiseMin: c.number('noiseMin', fallback: 0.9),
    noiseMax: c.number('noiseMax', fallback: 1.1),
    priceHintTolerance: c.number('priceHintTolerance', fallback: 5),
    dangerRentMultiple: c.number('dangerRentMultiple', fallback: 2),
  );

  /// Money you start with (₹). You must finish with MORE than this to win.
  final double startCash;

  /// Days the stall is open. Survive them all to finish the game.
  final int days;

  /// Rent for the stall (₹ per day). A **fixed cost**: you pay it even if
  /// you sell nothing.
  final double fixedCostPerDay;

  /// Ingredients for one cup (₹). A **variable cost**: the more cups you
  /// make, the more you pay.
  final double variableCostPerUnit;

  /// Demand line: customers = A − B × price. [demandA] is how many would
  /// come if lemonade were free; [demandB] is how many you lose per ₹1 extra.
  final double demandA;
  final double demandB;

  /// Prices the player can pick (whole rupees).
  final int minPrice;
  final int maxPrice;

  /// Most cups you can make in a day (the size of your cooler).
  final int maxQuantity;

  /// Starting values for the price and quantity pickers on the play screen.
  final int startPrice;
  final int startQuantity;

  /// Weather: how it changes the number of customers, and how often it happens.
  final double sunnyMultiplier;
  final double sunnyProbability;
  final double normalMultiplier;
  final double normalProbability;
  final double rainyMultiplier;
  final double rainyProbability;

  /// Exam day: fewer students come out to buy (× 0.7), with this chance.
  final double examMultiplier;
  final double examProbability;

  /// Chance the weather forecast is right (1.0 = always right).
  final double forecastAccuracy;

  /// Random luck in the number of customers: × a number between these two.
  final double noiseMin;
  final double noiseMax;

  /// How far (₹) from the best price before we give a "price too high/low" hint.
  final double priceHintTolerance;

  /// Warn the player when cash is below this many days of rent.
  final double dangerRentMultiple;

  /// Cash below this is "danger": one bad day could make you bankrupt.
  double get dangerCash => fixedCostPerDay * dangerRentMultiple;

  /// How much [w] multiplies the number of customers.
  double weatherMultiplier(Weather w) => switch (w) {
    Weather.sunny => sunnyMultiplier,
    Weather.normal => normalMultiplier,
    Weather.rainy => rainyMultiplier,
  };

  /// How likely [w] is on any day.
  double weatherProbability(Weather w) => switch (w) {
    Weather.sunny => sunnyProbability,
    Weather.normal => normalProbability,
    Weather.rainy => rainyProbability,
  };
}
