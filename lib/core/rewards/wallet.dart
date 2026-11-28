/// The player's rewards: coins, experience points (XP), daily streak and badges.
///
/// Like game states, a [Wallet] is immutable: earning coins creates a new
/// wallet with [copyWith]. It is saved on the phone as JSON (and copied to the
/// cloud when the player has an account).
class Wallet {
  const Wallet({
    this.coins = 0,
    this.xp = 0,
    this.streak = 0,
    this.lastDailyClaim,
    this.achievements = const {},
    this.gamesWon = const {},
    this.gamesFinished = 0,
    this.hardWins = 0,
  });

  /// Coins the player has collected. They go up with every finished game.
  final int coins;

  /// Experience points: every coin ever earned also counts as 1 XP. Coins could
  /// be spent one day, but XP never goes down, so the level never drops.
  final int xp;

  /// How many days in a row the daily bonus has been claimed.
  final int streak;

  /// The last day the daily bonus was claimed, as 'yyyy-mm-dd' (null = never).
  final String? lastDailyClaim;

  /// Ids of the badges the player has unlocked (see [Achievement]).
  final Set<String> achievements;

  /// Ids of the games the player has won at least once.
  final Set<String> gamesWon;

  /// Games played to the end (won or lost).
  final int gamesFinished;

  /// Games won on Hard difficulty.
  final int hardWins;

  Wallet copyWith({
    int? coins,
    int? xp,
    int? streak,
    String? lastDailyClaim,
    Set<String>? achievements,
    Set<String>? gamesWon,
    int? gamesFinished,
    int? hardWins,
  }) => Wallet(
    coins: coins ?? this.coins,
    xp: xp ?? this.xp,
    streak: streak ?? this.streak,
    lastDailyClaim: lastDailyClaim ?? this.lastDailyClaim,
    achievements: achievements ?? this.achievements,
    gamesWon: gamesWon ?? this.gamesWon,
    gamesFinished: gamesFinished ?? this.gamesFinished,
    hardWins: hardWins ?? this.hardWins,
  );

  Map<String, dynamic> toJson() => {
    'coins': coins,
    'xp': xp,
    'streak': streak,
    'lastDailyClaim': lastDailyClaim,
    'achievements': achievements.toList()..sort(),
    'gamesWon': gamesWon.toList()..sort(),
    'gamesFinished': gamesFinished,
    'hardWins': hardWins,
  };

  /// Reads a saved wallet. Anything missing or broken becomes 0 / empty,
  /// so a damaged save can never crash the app.
  factory Wallet.fromJson(Map<String, dynamic> json) {
    int toInt(Object? v) => v is num ? v.toInt() : 0;
    Set<String> toSet(Object? v) => v is List ? {for (final x in v) x.toString()} : <String>{};
    final last = json['lastDailyClaim'];
    return Wallet(
      coins: toInt(json['coins']),
      xp: toInt(json['xp']),
      streak: toInt(json['streak']),
      lastDailyClaim: last is String ? last : null,
      achievements: toSet(json['achievements']),
      gamesWon: toSet(json['gamesWon']),
      gamesFinished: toInt(json['gamesFinished']),
      hardWins: toInt(json['hardWins']),
    );
  }
}

/// Where a player is on the level ladder, worked out from their XP.
class LevelInfo {
  const LevelInfo({required this.level, required this.xpIntoLevel, required this.xpForNextLevel});

  /// Current level, starting at 1.
  final int level;

  /// XP earned since reaching this level.
  final int xpIntoLevel;

  /// XP needed to go from this level to the next one.
  final int xpForNextLevel;

  /// How far through the level the player is, from 0.0 to 1.0 (for a progress bar).
  double get progress => xpForNextLevel == 0 ? 0 : xpIntoLevel / xpForNextLevel;

  /// Each level needs a bit more XP than the last: [base] XP for level 1 → 2,
  /// then [step] more for every level after. This keeps early levels quick
  /// (fun!) and later ones a real achievement.
  ///
  /// Example with base 100 and step 50: level 2 at 100 XP, level 3 at
  /// 100 + 150 = 250 XP, level 4 at 250 + 200 = 450 XP.
  static LevelInfo fromXp(int xp, {int base = 100, int step = 50}) {
    var level = 1;
    var remaining = xp < 0 ? 0 : xp;
    var need = base;
    while (remaining >= need) {
      remaining -= need;
      level += 1;
      need = base + step * (level - 1);
    }
    return LevelInfo(level: level, xpIntoLevel: remaining, xpForNextLevel: need);
  }
}
