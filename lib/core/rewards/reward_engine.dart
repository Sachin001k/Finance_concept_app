import 'dart:math' as math;

import '../engine/game_config.dart';
import '../engine/game_outcome.dart';
import 'achievement.dart';
import 'wallet.dart';

/// The numbers behind the rewards, read from `assets/config/rewards.json`
/// so Purvansh can make rewards more or less generous without touching code.
class RewardRules {
  const RewardRules({
    this.finishCoins = 10,
    this.winCoins = 25,
    this.scorePerCoin = 5,
    this.maxScoreCoins = 20,
    this.firstWinCoins = 50,
    this.easyMultiplier = 1.0,
    this.normalMultiplier = 1.25,
    this.hardMultiplier = 1.5,
    this.dailyBaseCoins = 5,
    this.dailyMaxStreakBonus = 7,
    this.levelBaseXp = 100,
    this.levelStepXp = 50,
  });

  factory RewardRules.fromConfig(GameConfig c) => RewardRules(
    finishCoins: c.integer('finishCoins', fallback: 10),
    winCoins: c.integer('winCoins', fallback: 25),
    scorePerCoin: c.number('scorePerCoin', fallback: 5),
    maxScoreCoins: c.integer('maxScoreCoins', fallback: 20),
    firstWinCoins: c.integer('firstWinCoins', fallback: 50),
    easyMultiplier: c.number('multiplier.easy', fallback: 1.0),
    normalMultiplier: c.number('multiplier.normal', fallback: 1.25),
    hardMultiplier: c.number('multiplier.hard', fallback: 1.5),
    dailyBaseCoins: c.integer('daily.baseCoins', fallback: 5),
    dailyMaxStreakBonus: c.integer('daily.maxStreakDays', fallback: 7),
    levelBaseXp: c.integer('level.baseXp', fallback: 100),
    levelStepXp: c.integer('level.stepXp', fallback: 50),
  );

  /// Coins for playing a game to the end, win or lose (trying is rewarded).
  final int finishCoins;

  /// Extra coins for winning.
  final int winCoins;

  /// Every [scorePerCoin] points of score is worth 1 coin...
  final double scorePerCoin;

  /// ...up to this many coins, so games with big scores don't pay too much.
  final int maxScoreCoins;

  /// One-time bonus the first time the player wins a particular game.
  final int firstWinCoins;

  /// Harder games pay more: the game's coins are multiplied by these.
  final double easyMultiplier;
  final double normalMultiplier;
  final double hardMultiplier;

  /// Daily bonus = [dailyBaseCoins] × streak day, with the streak counted up
  /// to [dailyMaxStreakBonus] days (so day 7 and later pay the most).
  final int dailyBaseCoins;
  final int dailyMaxStreakBonus;

  /// Level ladder (see [LevelInfo.fromXp]).
  final int levelBaseXp;
  final int levelStepXp;

  double multiplierFor(Difficulty d) => switch (d) {
    Difficulty.easy => easyMultiplier,
    Difficulty.normal => normalMultiplier,
    Difficulty.hard => hardMultiplier,
  };

  LevelInfo levelOf(int xp) => LevelInfo.fromXp(xp, base: levelBaseXp, step: levelStepXp);
}

/// One line of the "how you earned it" list, e.g. ("Won the game", 25).
class RewardLine {
  const RewardLine(this.label, this.coins);

  final String label;
  final int coins;
}

/// What a reward did: the new wallet plus everything to celebrate on screen.
class RewardResult {
  const RewardResult({
    required this.wallet,
    required this.coinsEarned,
    required this.lines,
    this.newAchievements = const [],
    this.leveledUpTo,
  });

  final Wallet wallet;

  /// Total coins added (game coins + badge bonuses).
  final int coinsEarned;
  final List<RewardLine> lines;

  /// Badges unlocked by this reward.
  final List<Achievement> newAchievements;

  /// The new level if the player went up a level, otherwise null.
  final int? leveledUpTo;
}

/// Works out coins, XP, streaks and badges. Pure Dart with no clock: today's
/// date is passed in, so every rule can be unit-tested.
class RewardEngine {
  const RewardEngine([this.rules = const RewardRules()]);

  final RewardRules rules;

  /// Coins for a finished game.
  ///
  /// coins = (finish + win bonus + score coins) × difficulty multiplier, rounded,
  /// plus the first-win bonus. Abandoned games earn nothing.
  RewardResult forGame({
    required Wallet wallet,
    required String gameId,
    required GameOutcome outcome,
    required Difficulty difficulty,
  }) {
    if (outcome.type == OutcomeType.abandoned) {
      return RewardResult(wallet: wallet, coinsEarned: 0, lines: const []);
    }
    final won = outcome.type == OutcomeType.win;
    final lines = <RewardLine>[RewardLine('Finished the game', rules.finishCoins)];
    if (won) lines.add(RewardLine('Won!', rules.winCoins));

    // Score coins: 1 coin per [scorePerCoin] points, never below 0 and never above the cap.
    final scoreCoins = math.min(rules.maxScoreCoins, math.max(0, (outcome.score / rules.scorePerCoin).floor()));
    if (scoreCoins > 0) lines.add(RewardLine('Score ${outcome.score.round()}', scoreCoins));

    // Harder difficulty pays more. The extra is shown as its own line.
    final subtotal = lines.fold(0, (sum, l) => sum + l.coins);
    final multiplied = (subtotal * rules.multiplierFor(difficulty)).round();
    if (multiplied != subtotal) {
      lines.add(RewardLine('${difficulty.label} bonus ×${rules.multiplierFor(difficulty)}', multiplied - subtotal));
    }

    final firstWin = won && !wallet.gamesWon.contains(gameId);
    if (firstWin) lines.add(RewardLine('First win in this game', rules.firstWinCoins));

    final earned = lines.fold(0, (sum, l) => sum + l.coins);
    final next = wallet.copyWith(
      coins: wallet.coins + earned,
      xp: wallet.xp + earned,
      gamesFinished: wallet.gamesFinished + 1,
      gamesWon: won ? {...wallet.gamesWon, gameId} : wallet.gamesWon,
      hardWins: won && difficulty == Difficulty.hard ? wallet.hardWins + 1 : wallet.hardWins,
    );
    return _withAchievements(before: wallet, after: next, lines: lines);
  }

  /// True if the daily bonus can be claimed on [today] ('yyyy-mm-dd').
  bool canClaimDaily(Wallet w, String today) => w.lastDailyClaim != today;

  /// The streak the player would be on after claiming today: one more than
  /// before if they claimed yesterday, otherwise back to day 1.
  int streakIfClaimed(Wallet w, {required String today, required String yesterday}) {
    if (w.lastDailyClaim == today) return w.streak;
    return w.lastDailyClaim == yesterday ? w.streak + 1 : 1;
  }

  /// Coins the daily bonus pays on a given streak day: base × day, capped.
  int dailyCoins(int streakDay) => rules.dailyBaseCoins * math.min(streakDay, rules.dailyMaxStreakBonus);

  /// Claims the daily bonus. [today] and [yesterday] are 'yyyy-mm-dd' strings
  /// worked out by the app (the domain never reads the clock itself).
  RewardResult claimDaily(Wallet wallet, {required String today, required String yesterday}) {
    if (!canClaimDaily(wallet, today)) {
      return RewardResult(wallet: wallet, coinsEarned: 0, lines: const []);
    }
    final streak = streakIfClaimed(wallet, today: today, yesterday: yesterday);
    final coins = dailyCoins(streak);
    final lines = [RewardLine('Daily bonus (day $streak)', coins)];
    final next = wallet.copyWith(
      coins: wallet.coins + coins,
      xp: wallet.xp + coins,
      streak: streak,
      lastDailyClaim: today,
    );
    return _withAchievements(before: wallet, after: next, lines: lines);
  }

  /// Unlocks any badges that just became true and adds their bonus coins.
  /// Runs a second pass because a badge bonus can push coins over a badge
  /// threshold too (e.g. reaching 500 coins).
  RewardResult _withAchievements({required Wallet before, required Wallet after, required List<RewardLine> lines}) {
    var w = after;
    final unlocked = <Achievement>[];
    for (var pass = 0; pass < 2; pass++) {
      for (final a in allAchievements) {
        if (w.achievements.contains(a.id) || !a.isUnlocked(w)) continue;
        unlocked.add(a);
        lines.add(RewardLine('Badge: ${a.title}', a.bonusCoins));
        w = w.copyWith(coins: w.coins + a.bonusCoins, xp: w.xp + a.bonusCoins, achievements: {...w.achievements, a.id});
      }
    }
    final levelBefore = rules.levelOf(before.xp).level;
    final levelAfter = rules.levelOf(w.xp).level;
    return RewardResult(
      wallet: w,
      coinsEarned: w.coins - before.coins,
      lines: lines,
      newAchievements: unlocked,
      leveledUpTo: levelAfter > levelBefore ? levelAfter : null,
    );
  }
}
