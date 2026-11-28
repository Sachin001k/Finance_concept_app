import '../../../core/engine/game_state.dart';
import 'day_conditions.dart';
import 'day_report.dart';
import 'stall_rules.dart';

/// How the stall is doing.
enum StallStatus {
  /// Still open for business.
  playing,

  /// Survived every day and finished with more cash than at the start.
  won,

  /// Cash fell below one day's rent: you can't pay to open tomorrow.
  bankrupt,

  /// Survived every day but didn't end with more cash than you started with.
  noProfit,
}

/// The stall at the start of a day.
class StallState extends GameState {
  const StallState({
    required this.rules,
    required this.day,
    required this.cash,
    required this.next,
    this.status = StallStatus.playing,
    this.reports = const [],
  });

  /// The numbers for this game (kept in the state so each turn can read them).
  final StallRules rules;

  /// The day about to be played, starting at 1. Once over, the last day played.
  final int day;

  /// Money in the cash box (₹).
  final double cash;

  /// Conditions for the day about to be played. The screen shows only
  /// [DayConditions.forecast] and [DayConditions.examDay]; the real weather
  /// stays secret until the day is played.
  final DayConditions next;

  final StallStatus status;

  /// One report per day played.
  final List<DayReport> reports;

  @override
  int get turn => reports.length;

  @override
  bool get isOver => status != StallStatus.playing;

  /// Profit or loss so far: cash now − cash at the start.
  double get totalProfit => cash - rules.startCash;

  StallState copyWith({int? day, double? cash, DayConditions? next, StallStatus? status, List<DayReport>? reports}) =>
      StallState(
        rules: rules,
        day: day ?? this.day,
        cash: cash ?? this.cash,
        next: next ?? this.next,
        status: status ?? this.status,
        reports: reports ?? this.reports,
      );
}
