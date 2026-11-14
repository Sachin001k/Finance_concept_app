import '../random/random_source.dart';
import 'chart_series.dart';
import 'game_config.dart';
import 'game_info.dart';
import 'game_outcome.dart';
import 'game_state.dart';
import 'turn_result.dart';
import 'validation_result.dart';

/// The contract every EconPlay game follows. S = the game's state, A = the
/// player's action.
///
/// Because every game has the same turn cycle (check move → play turn →
/// log → maybe end), one controller, one logger and one results screen work
/// for all games. A new game only has to fill in these methods.
abstract class EconGame<S extends GameState, A extends PlayerAction> {
  const EconGame();

  GameInfo get info;

  /// Builds day/round 0 from the JSON config.
  S initialState(GameConfig config, RandomSource rng);

  /// Checks the action is legal BEFORE applying it (e.g. hours add up to 10).
  ValidationResult validate(S state, A action);

  /// The heart of the game: old state + decision → new state, events, insights.
  /// Must be pure: no I/O, no DateTime.now(), randomness only via [rng].
  TurnResult<S> applyTurn(S state, A action, RandomSource rng);

  /// Called when state.isOver: win/lose, score, summary, learning line.
  GameOutcome evaluate(S state);

  /// Chart data for the play and results screens.
  List<ChartSeries> charts(List<S> history);

  /// What gets stored in the `turns.state_json` column.
  Map<String, dynamic> toLog(S state);
}
