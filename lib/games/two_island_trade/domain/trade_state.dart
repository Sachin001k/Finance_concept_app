import '../../../core/engine/game_state.dart';
import 'bundle.dart';
import 'island.dart';
import 'trade_deal.dart';
import 'trade_phase.dart';
import 'trade_rules.dart';

/// Where the two islands are in the game.
///
/// Values are filled in phase by phase: the "alone" bundles after phase 1,
/// production after phase 2, the deal after phase 3. Until then they are null.
class TradeState extends GameState {
  const TradeState({
    required this.rules,
    this.phase = TradePhase.autarky,
    this.turn = 0,
    this.autarkyHoursA,
    this.autarkyHoursB,
    this.autarkyA,
    this.autarkyB,
    this.prodHoursA,
    this.prodHoursB,
    this.prodA,
    this.prodB,
    this.deal,
    this.tradeTries = 0,
  });

  /// The numbers for this game (kept in the state so each turn can read them).
  final TradeRules rules;

  final TradePhase phase;

  /// How many actions have been played so far.
  @override
  final int turn;

  /// Fishing hours chosen when living alone (phase 1).
  final int? autarkyHoursA;
  final int? autarkyHoursB;

  /// What each island made and ate when living alone: the baseline to beat.
  final Bundle? autarkyA;
  final Bundle? autarkyB;

  /// Fishing hours chosen in the Specialise phase (phase 2).
  final int? prodHoursA;
  final int? prodHoursB;

  /// What each island makes after specialising (before trading).
  final Bundle? prodA;
  final Bundle? prodB;

  /// The latest trade proposed (phase 3).
  final TradeDeal? deal;

  /// How many trades have been proposed so far.
  final int tradeTries;

  Island get a => rules.a;
  Island get b => rules.b;

  @override
  bool get isOver => phase == TradePhase.finished;

  /// What island A ends up with: production after trading (null before a deal).
  Bundle? get finalA => (deal == null || prodA == null) ? null : deal!.finalA(prodA!);

  /// What island B ends up with: production after trading (null before a deal).
  Bundle? get finalB => (deal == null || prodB == null) ? null : deal!.finalB(prodB!);

  /// True if island A is better off after trading than when living alone.
  bool get aBetterOff => finalA != null && autarkyA != null && finalA!.dominates(autarkyA!);

  /// True if island B is better off after trading than when living alone.
  bool get bBetterOff => finalB != null && autarkyB != null && finalB!.dominates(autarkyB!);

  /// The goal of the game: BOTH islands better off — trade helps everyone.
  bool get bothBetterOff => aBetterOff && bBetterOff;

  /// Trades the player may still propose.
  int get triesLeft => rules.maxTradeTries - tradeTries;

  TradeState copyWith({
    TradePhase? phase,
    int? turn,
    int? autarkyHoursA,
    int? autarkyHoursB,
    Bundle? autarkyA,
    Bundle? autarkyB,
    int? prodHoursA,
    int? prodHoursB,
    Bundle? prodA,
    Bundle? prodB,
    TradeDeal? deal,
    int? tradeTries,
  }) => TradeState(
    rules: rules,
    phase: phase ?? this.phase,
    turn: turn ?? this.turn,
    autarkyHoursA: autarkyHoursA ?? this.autarkyHoursA,
    autarkyHoursB: autarkyHoursB ?? this.autarkyHoursB,
    autarkyA: autarkyA ?? this.autarkyA,
    autarkyB: autarkyB ?? this.autarkyB,
    prodHoursA: prodHoursA ?? this.prodHoursA,
    prodHoursB: prodHoursB ?? this.prodHoursB,
    prodA: prodA ?? this.prodA,
    prodB: prodB ?? this.prodB,
    deal: deal ?? this.deal,
    tradeTries: tradeTries ?? this.tradeTries,
  );
}
