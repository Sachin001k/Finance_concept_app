import '../../../core/engine/game_state.dart';
import 'activity.dart';
import 'island_rules.dart';

/// Whether the player is still on the island, rescued, or out of supplies.
enum IslandStatus { playing, won, lost }

/// What happened on one day, kept for charts and the results screen.
class DayLog {
  const DayLog({
    required this.day,
    required this.hours,
    required this.food,
    required this.water,
    required this.wood,
    required this.shelter,
    this.eventId,
  });

  final int day;
  final Map<Activity, int> hours;

  /// Night event that happened, e.g. 'storm' (null if a quiet night).
  final String? eventId;

  /// Stocks at the end of the day (after the night).
  final int food;
  final int water;
  final int wood;
  final int shelter;
}

/// The island at the start of a day.
class IslandState extends GameState {
  const IslandState({
    required this.rules,
    required this.day,
    required this.food,
    required this.water,
    required this.wood,
    required this.shelter,
    this.status = IslandStatus.playing,
    this.log = const [],
  });

  /// The numbers for this game (kept in the state so each turn can read them).
  final IslandRules rules;

  /// The day being played, starting at 1. If lost, the day it went wrong.
  final int day;
  final int food;
  final int water;
  final int wood;
  final int shelter;
  final IslandStatus status;
  final List<DayLog> log;

  @override
  int get turn => log.length;

  @override
  bool get isOver => status != IslandStatus.playing;

  /// Full days survived: all of them if won, otherwise the days before the bad one.
  int get daysSurvived => status == IslandStatus.won ? rules.days : day - 1;

  IslandState copyWith({
    int? day,
    int? food,
    int? water,
    int? wood,
    int? shelter,
    IslandStatus? status,
    List<DayLog>? log,
  }) => IslandState(
    rules: rules,
    day: day ?? this.day,
    food: food ?? this.food,
    water: water ?? this.water,
    wood: wood ?? this.wood,
    shelter: shelter ?? this.shelter,
    status: status ?? this.status,
    log: log ?? this.log,
  );
}
