import '../../../core/engine/game_state.dart';
import 'activity.dart';

/// Every move a player can make in Island Choices. (There is only one kind,
/// but `sealed` keeps the same pattern as games with several kinds of move.)
sealed class IslandAction extends PlayerAction {
  const IslandAction();
}

/// "Today I'll spend 3 hours fishing, 2 collecting water, 5 gathering wood."
final class AllocateHoursAction extends IslandAction {
  const AllocateHoursAction(this.hours);

  final Map<Activity, int> hours;

  /// Hours for [a], or 0 if not mentioned.
  int of(Activity a) => hours[a] ?? 0;

  int get total => Activity.values.fold(0, (sum, a) => sum + of(a));

  @override
  Map<String, dynamic> toJson() => {for (final a in Activity.values) a.name: of(a)};
}
