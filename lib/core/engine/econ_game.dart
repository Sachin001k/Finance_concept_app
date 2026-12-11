import '../random/random_source.dart';
import 'chart_series.dart';
import 'game_config.dart';
import 'game_info.dart';
import 'game_outcome.dart';
import 'game_state.dart';
import 'play_review.dart';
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

  /// Same as [charts], for shared code (like the Results screen) that only
  /// knows the history as a list of plain [GameState]s. Inside this class `S`
  /// is the game's real state type, so `cast<S>()` gives [charts] the list
  /// type it expects. (Passing a `List<GameState>` straight to [charts] would
  /// crash with a type error.)
  List<ChartSeries> chartsFor(List<GameState> history) => charts(history.cast<S>());

  /// The "optimized answer" for a finished game: the player's moves next to
  /// the best possible moves with the same luck, an optimality score and tips.
  /// [history] is every state of the game, from the start to the end.
  PlayReview review(List<S> history);

  /// Same as [review], for shared code that only knows plain [GameState]s
  /// (see [chartsFor] for why the cast is needed).
  PlayReview reviewFor(List<GameState> history) => review(history.cast<S>());

  /// What gets stored in the `turns.state_json` column.
  Map<String, dynamic> toLog(S state);
}
