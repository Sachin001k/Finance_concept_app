/// The snapshot of a game after a turn (stock levels, prices, cash ...).
///
/// Each game makes its own subclass. States are *immutable*: a turn never
/// changes the old state, it creates a new one. Keeping every old state gives
/// us charts, logging and replays for free.
abstract class GameState {
  const GameState();

  /// How many turns (days, rounds, quarters) have been played so far.
  int get turn;

  /// True once the game has ended (won or lost).
  bool get isOver;
}

/// One decision made by the player in a turn (e.g. "set price to 30").
abstract class PlayerAction {
  const PlayerAction();

  /// Turns the action into a map so it can be saved in the database.
  Map<String, dynamic> toJson();
}
