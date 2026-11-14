import '../events/game_event.dart';
import 'game_state.dart';
import 'insight.dart';

/// Everything a turn produced: the new state, what happened by luck, and
/// the explanations to show the player.
class TurnResult<S extends GameState> {
  const TurnResult({required this.state, this.events = const [], this.insights = const []});

  final S state;
  final List<GameEvent> events;
  final List<Insight> insights;
}
