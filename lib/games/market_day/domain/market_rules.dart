import '../../../core/engine/game_config.dart';
import 'market_curves.dart';
import 'market_shock.dart';

/// All the numbers that make Market Day easy or hard (DESIGN.md §7.2).
///
/// They come from `assets/config/market_day.json`. The values after
/// `fallback:` are the defaults used if the JSON is missing a number.
class MarketRules {
  const MarketRules({
    this.rounds = 8,
    this.demandA = 100,
    this.demandB = 2,
    this.supplyC = 10,
    this.supplyD = 1,
    this.minPrice = 5,
    this.maxPrice = 60,
    this.startPrice = 20,
    this.winAvgBalance = 80,
    this.shockStartRound = 3,
    this.shockProbability = 0.35,
    this.showCurves = true,
    this.showPreview = true,
    this.shocks = MarketShock.defaults,
  });

  factory MarketRules.fromConfig(GameConfig c) => MarketRules(
    rounds: c.integer('rounds', fallback: 8),
    demandA: c.number('demandA', fallback: 100),
    demandB: c.number('demandB', fallback: 2),
    supplyC: c.number('supplyC', fallback: 10),
    supplyD: c.number('supplyD', fallback: 1),
    minPrice: c.integer('minPrice', fallback: 5),
    maxPrice: c.integer('maxPrice', fallback: 60),
    startPrice: c.integer('startPrice', fallback: 20),
    winAvgBalance: c.number('winAvgBalance', fallback: 80),
    shockStartRound: c.integer('shockStartRound', fallback: 3),
    shockProbability: c.number('shockProbability', fallback: 0.35),
    showCurves: c.flag('showCurves', fallback: true),
    showPreview: c.flag('showPreview', fallback: true),
    shocks: c.events.isEmpty ? MarketShock.defaults : [for (final e in c.events) MarketShock.fromJson(e)],
  );

  /// How many market days (rounds) one game lasts.
  final int rounds;

  /// The starting demand line Qd = a − b·P and supply line Qs = c + d·P.
  final double demandA;
  final double demandB;
  final double supplyC;
  final double supplyD;

  /// Lowest and highest price (in whole rupees) the player may choose.
  final int minPrice;
  final int maxPrice;

  /// Where the price picker starts in round 1.
  final int startPrice;

  /// Average balance score needed to win (0–100).
  final double winAvgBalance;

  /// First round in which a shock can hit (shocks are news, so not on day 1).
  final int shockStartRound;

  /// Chance that a shock hits in a round (from [shockStartRound] on).
  final double shockProbability;

  /// Show the equilibrium (balance point) on the chart before the player
  /// chooses? Off on Hard: the player must spot where the lines cross.
  final bool showCurves;

  /// Show buyers/sellers/shortage for the chosen price before playing it?
  final bool showPreview;

  /// The news events that can shift the market.
  final List<MarketShock> shocks;

  /// The market on day 1, before any shock.
  MarketCurves get startCurves => MarketCurves(demandA: demandA, demandB: demandB, supplyC: supplyC, supplyD: supplyD);
}
