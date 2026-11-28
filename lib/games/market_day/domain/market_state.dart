import '../../../core/engine/game_state.dart';
import 'market_curves.dart';
import 'market_rules.dart';
import 'market_shock.dart';

/// What happened in one round at one price: who wanted what, and how balanced it was.
class RoundResult {
  const RoundResult({
    required this.round,
    required this.price,
    required this.quantityDemanded,
    required this.quantitySupplied,
    required this.traded,
    required this.shortage,
    required this.surplus,
    required this.balance,
    required this.equilibriumPrice,
    required this.equilibriumQuantity,
  });

  final int round;
  final int price;

  /// Qd: kilos buyers wanted at this price.
  final double quantityDemanded;

  /// Qs: kilos sellers brought at this price.
  final double quantitySupplied;

  /// Kilos actually sold = the smaller of Qd and Qs.
  final double traded;

  /// Kilos buyers wanted but could not get (0 if none).
  final double shortage;

  /// Kilos sellers brought but could not sell (0 if none).
  final double surplus;

  /// Balance score 0–100 (100 = buyers and sellers matched exactly).
  final double balance;

  /// The balance price and quantity of this round's market, revealed afterwards.
  final double equilibriumPrice;
  final double equilibriumQuantity;
}

/// The fruit market at the start of a round, waiting for the player's price.
class MarketState extends GameState {
  const MarketState({
    required this.rules,
    required this.round,
    required this.market,
    this.results = const [],
    this.shocksSoFar = const [],
    this.newShock,
    this.previousMarket,
  });

  /// The numbers for this game (kept in the state so each turn can read them).
  final MarketRules rules;

  /// The round about to be played, starting at 1.
  final int round;

  /// This round's demand and supply lines (any shocks are already included).
  final MarketCurves market;

  /// One entry per round played so far.
  final List<RoundResult> results;

  /// Every shock that has hit so far, oldest first. They all still apply.
  final List<MarketShock> shocksSoFar;

  /// The shock that hit at the start of THIS round, so the screen can
  /// announce it before the player picks a price (null = no news today).
  final MarketShock? newShock;

  /// The market before [newShock] hit, so the chart can show the old lines
  /// next to the new ones (null when there is no news today).
  final MarketCurves? previousMarket;

  @override
  int get turn => results.length;

  @override
  bool get isOver => results.length >= rules.rounds;

  /// Average balance score so far (0 before the first round).
  /// Economics: how well, on average, your prices matched buyers to sellers.
  double get averageBalance => results.isEmpty ? 0 : results.fold(0.0, (sum, r) => sum + r.balance) / results.length;

  /// The best average still possible if every remaining round scores 100.
  /// When this drops below the win line, a win is out of reach.
  double get bestPossibleAverage {
    final played = results.fold(0.0, (sum, r) => sum + r.balance);
    final left = rules.rounds - results.length;
    return rules.rounds <= 0 ? 0 : (played + 100.0 * left) / rules.rounds;
  }

  MarketState copyWith({
    int? round,
    MarketCurves? market,
    List<RoundResult>? results,
    List<MarketShock>? shocksSoFar,
    MarketShock? newShock,
    MarketCurves? previousMarket,
    bool clearNews = false,
  }) => MarketState(
    rules: rules,
    round: round ?? this.round,
    market: market ?? this.market,
    results: results ?? this.results,
    shocksSoFar: shocksSoFar ?? this.shocksSoFar,
    newShock: clearNews ? null : (newShock ?? this.newShock),
    previousMarket: clearNews ? null : (previousMarket ?? this.previousMarket),
  );
}
