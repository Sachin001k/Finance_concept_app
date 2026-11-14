import '../core/registry/game_registry.dart';
import 'island_choices/domain/island_choices_game.dart';

/// Every playable game. Add a game here when its sprint is done, and add its
/// play screen to `playScreens` in `lib/app/router.dart`.
const List<GameEntry> allGames = [
  GameEntry(game: IslandChoicesGame(), configAsset: 'assets/config/island_choices.json'),
];
