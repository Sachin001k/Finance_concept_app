import 'wallet.dart';

/// A badge the player can unlock, e.g. "First win".
///
/// [isUnlocked] looks at the wallet *after* a reward has been added, so a
/// badge unlocks the moment its condition becomes true.
class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.iconName,
    required this.bonusCoins,
    required this.isUnlocked,
  });

  final String id;
  final String title;

  /// How to earn it, shown on the badge (also when still locked).
  final String description;

  /// Icon name, turned into a real icon by the UI (core code can't use Flutter).
  final String iconName;

  /// Extra coins given once, when the badge unlocks.
  final int bonusCoins;

  final bool Function(Wallet w) isUnlocked;
}

/// The ids of the five core games, used by the "All-rounder" badge.
const List<String> coreGameIds = ['island_choices', 'market_day', 'startup_stall', 'two_island_trade', 'central_bank'];

/// Every badge in the game. Add a new one here and it appears everywhere.
final List<Achievement> allAchievements = [
  Achievement(
    id: 'first_game',
    title: 'First steps',
    description: 'Finish any game.',
    iconName: 'flag',
    bonusCoins: 10,
    isUnlocked: (w) => w.gamesFinished >= 1,
  ),
  Achievement(
    id: 'first_win',
    title: 'First win',
    description: 'Win any game.',
    iconName: 'trophy',
    bonusCoins: 20,
    isUnlocked: (w) => w.gamesWon.isNotEmpty,
  ),
  Achievement(
    id: 'ten_games',
    title: 'Practice makes perfect',
    description: 'Finish 10 games.',
    iconName: 'repeat',
    bonusCoins: 40,
    isUnlocked: (w) => w.gamesFinished >= 10,
  ),
  Achievement(
    id: 'three_games_won',
    title: 'Explorer',
    description: 'Win 3 different games.',
    iconName: 'explore',
    bonusCoins: 50,
    isUnlocked: (w) => w.gamesWon.length >= 3,
  ),
  Achievement(
    id: 'all_rounder',
    title: 'Economist',
    description: 'Win all 5 core games.',
    iconName: 'school',
    bonusCoins: 150,
    isUnlocked: (w) => coreGameIds.every(w.gamesWon.contains),
  ),
  Achievement(
    id: 'hard_win',
    title: 'Brave mind',
    description: 'Win a game on Hard.',
    iconName: 'bolt',
    bonusCoins: 40,
    isUnlocked: (w) => w.hardWins >= 1,
  ),
  Achievement(
    id: 'streak_3',
    title: 'On a roll',
    description: 'Claim the daily bonus 3 days in a row.',
    iconName: 'fire',
    bonusCoins: 25,
    isUnlocked: (w) => w.streak >= 3,
  ),
  Achievement(
    id: 'streak_7',
    title: 'Week warrior',
    description: 'Claim the daily bonus 7 days in a row.',
    iconName: 'calendar',
    bonusCoins: 75,
    isUnlocked: (w) => w.streak >= 7,
  ),
  Achievement(
    id: 'rich_500',
    title: 'Saver',
    description: 'Have 500 coins at once.',
    iconName: 'savings',
    bonusCoins: 50,
    isUnlocked: (w) => w.coins >= 500,
  ),
];

/// Finds a badge by id (null if there is no such badge).
Achievement? achievementById(String id) {
  for (final a in allAchievements) {
    if (a.id == id) return a;
  }
  return null;
}
