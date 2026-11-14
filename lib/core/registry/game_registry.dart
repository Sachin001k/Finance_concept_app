import '../engine/econ_game.dart';
import '../engine/game_info.dart';
import '../engine/game_state.dart';

/// One playable game: its rules plus where its config file lives.
///
/// The play *screen* is not stored here, because screens are Flutter widgets
/// and `lib/core` must stay pure Dart. The router maps a game id to its screen.
class GameEntry {
  const GameEntry({required this.game, required this.configAsset});

  final EconGame<GameState, PlayerAction> game;

  /// e.g. 'assets/config/island_choices.json'
  final String configAsset;

  GameInfo get info => game.info;
}

/// The list of all games that can be played in the app.
class GameRegistry {
  const GameRegistry(this.games);

  final List<GameEntry> games;

  /// Finds a game by id, or returns null if there is no such game.
  GameEntry? byId(String id) {
    for (final g in games) {
      if (g.info.id == id) return g;
    }
    return null;
  }
}
