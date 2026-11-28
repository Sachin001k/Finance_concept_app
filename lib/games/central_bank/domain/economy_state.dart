import '../../../core/engine/game_state.dart';
import 'economy_params.dart';

/// Still playing, made it through every quarter, or ended early in a crisis.
///
/// "finished" does not mean "won": at the end the win rule is checked by
/// `CentralBankGame.isWin`.
enum EconomyStatus { playing, finished, crisis }

/// What happened in one quarter, kept for charts, insights and the score.
class QuarterLog {
  const QuarterLog({
    required this.quarter,
    required this.rateSet,
    required this.rateUsed,
    required this.realRate,
    required this.inflation,
    required this.outputGap,
    required this.unemployment,
    required this.growth,
    this.shockId,
  });

  /// 1 for the first quarter played, 2 for the next, …
  final int quarter;

  /// The rate the player chose this quarter (it only works NEXT quarter).
  final double rateSet;

  /// The rate chosen last quarter, which is the one that moved the economy now.
  final double rateUsed;

  /// r = rateUsed − inflation at the start of the quarter.
  final double realRate;

  /// The economy at the end of the quarter.
  final double inflation;
  final double outputGap;
  final double unemployment;
  final double growth;

  /// The shock that hit this quarter, e.g. 'oil_spike' (null if none).
  final String? shockId;
}

/// A snapshot of the economy at the start of a quarter (all numbers in %).
class EconomyState extends GameState {
  const EconomyState({
    required this.params,
    required this.quarter,
    required this.inflation,
    required this.outputGap,
    required this.unemployment,
    required this.growth,
    required this.policyRate,
    required this.prevRate,
    this.status = EconomyStatus.playing,
    this.log = const [],
  });

  /// The numbers for this game (kept in the state so each turn can read them).
  final EconomyParams params;

  /// How many quarters have been played (0 at the start).
  final int quarter;

  /// π — how fast prices are rising, % per year.
  final double inflation;

  /// y — output gap: how far the economy is running above (+) or below (−) its normal speed.
  final double outputGap;

  /// u — % of people who want a job but can't find one.
  final double unemployment;

  /// g — how fast the economy is growing, % per year.
  final double growth;

  /// i — the policy rate set most recently. Because of the delay, it will
  /// move the economy in the NEXT quarter.
  final double policyRate;

  /// The rate set the time before [policyRate].
  final double prevRate;

  final EconomyStatus status;
  final List<QuarterLog> log;

  @override
  int get turn => quarter;

  @override
  bool get isOver => status != EconomyStatus.playing;

  /// The quarter about to be played, starting at 1 (for "Quarter 3 of 12").
  int get currentQuarter => quarter + 1;

  /// Real interest rate the economy will feel next quarter: r = i − π.
  /// It's the rate after taking away inflation — the true cost of borrowing.
  double get realRate => policyRate - inflation;

  EconomyState copyWith({
    int? quarter,
    double? inflation,
    double? outputGap,
    double? unemployment,
    double? growth,
    double? policyRate,
    double? prevRate,
    EconomyStatus? status,
    List<QuarterLog>? log,
  }) => EconomyState(
    params: params,
    quarter: quarter ?? this.quarter,
    inflation: inflation ?? this.inflation,
    outputGap: outputGap ?? this.outputGap,
    unemployment: unemployment ?? this.unemployment,
    growth: growth ?? this.growth,
    policyRate: policyRate ?? this.policyRate,
    prevRate: prevRate ?? this.prevRate,
    status: status ?? this.status,
    log: log ?? this.log,
  );
}
