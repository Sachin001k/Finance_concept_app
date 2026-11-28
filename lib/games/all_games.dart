import '../core/registry/game_registry.dart';
import 'central_bank/domain/central_bank_game.dart';
import 'island_choices/domain/island_choices_game.dart';
import 'market_day/domain/market_day_game.dart';
import 'startup_stall/domain/startup_stall_game.dart';
import 'two_island_trade/domain/two_island_trade_game.dart';

/// Every playable game. Add a game here when its sprint is done, and add its
/// play screen to `playScreens` in `lib/app/router.dart`.
const List<GameEntry> allGames = [
  GameEntry(game: IslandChoicesGame(), configAsset: 'assets/config/island_choices.json'),
  GameEntry(game: MarketDayGame(), configAsset: 'assets/config/market_day.json'),
  GameEntry(game: StartupStallGame(), configAsset: 'assets/config/startup_stall.json'),
  GameEntry(game: TwoIslandTradeGame(), configAsset: 'assets/config/two_island_trade.json'),
  GameEntry(game: CentralBankGame(), configAsset: 'assets/config/central_bank.json'),
];
