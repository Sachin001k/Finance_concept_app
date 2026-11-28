import 'dart:convert';
import 'dart:io';

import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/engine/game_outcome.dart';
import 'package:econplay/core/rewards/reward_engine.dart';
import 'package:econplay/core/rewards/wallet.dart';
import 'package:flutter_test/flutter_test.dart';

GameOutcome outcome(OutcomeType t, double score) => GameOutcome(type: t, score: score, summary: '', learningLine: '');

void main() {
  const engine = RewardEngine();

  group('coins for a game', () {
    test('first Island win on Normal with score 92', () {
      final r = engine.forGame(
        wallet: const Wallet(),
        gameId: 'island_choices',
        outcome: outcome(OutcomeType.win, 92),
        difficulty: Difficulty.normal,
      );
      // finish 10 + win 25 + score ⌊92/5⌋ = 18 → 53; × 1.25 = 66.25 → 66;
      // + first win 50 = 116; + badges "First steps" 10 and "First win" 20 = 146.
      expect(r.coinsEarned, 146);
      expect(r.wallet.coins, 146);
      expect(r.wallet.xp, 146);
      expect(r.wallet.gamesWon, {'island_choices'});
      expect(r.newAchievements.map((a) => a.id), ['first_game', 'first_win']);
      expect(r.leveledUpTo, 2); // 146 XP ≥ 100 needed for level 2
    });

    test('a loss on Easy still pays for finishing, with no multiplier', () {
      final r = engine.forGame(
        wallet: const Wallet(gamesFinished: 3, achievements: {'first_game'}),
        gameId: 'market_day',
        outcome: outcome(OutcomeType.lose, 30),
        difficulty: Difficulty.easy,
      );
      expect(r.coinsEarned, 16); // 10 + ⌊30/5⌋ = 6
      expect(r.wallet.gamesWon, isEmpty);
      expect(r.wallet.gamesFinished, 4);
    });

    test('score coins are capped and never negative', () {
      final big = engine.forGame(
        wallet: const Wallet(achievements: {'first_game'}),
        gameId: 'startup_stall',
        outcome: outcome(OutcomeType.lose, 5000),
        difficulty: Difficulty.easy,
      );
      expect(big.coinsEarned, 10 + 20);
      final negative = engine.forGame(
        wallet: const Wallet(achievements: {'first_game'}),
        gameId: 'startup_stall',
        outcome: outcome(OutcomeType.lose, -300),
        difficulty: Difficulty.easy,
      );
      expect(negative.coinsEarned, 10);
    });

    test('second win of the same game gets no first-win bonus', () {
      final r = engine.forGame(
        wallet: const Wallet(gamesWon: {'island_choices'}, achievements: {'first_game', 'first_win'}),
        gameId: 'island_choices',
        outcome: outcome(OutcomeType.win, 0),
        difficulty: Difficulty.easy,
      );
      expect(r.coinsEarned, 35);
    });

    test('a Hard win unlocks "Brave mind"', () {
      final r = engine.forGame(
        wallet: const Wallet(gamesWon: {'island_choices'}, achievements: {'first_game', 'first_win'}),
        gameId: 'island_choices',
        outcome: outcome(OutcomeType.win, 0),
        difficulty: Difficulty.hard,
      );
      // (10 + 25) × 1.5 = 52.5 → 53, + badge 40.
      expect(r.coinsEarned, 93);
      expect(r.wallet.hardWins, 1);
      expect(r.newAchievements.single.id, 'hard_win');
    });

    test('abandoned games earn nothing', () {
      final r = engine.forGame(
        wallet: const Wallet(coins: 7),
        gameId: 'island_choices',
        outcome: outcome(OutcomeType.abandoned, 0),
        difficulty: Difficulty.normal,
      );
      expect(r.coinsEarned, 0);
      expect(r.wallet.coins, 7);
    });
  });

  group('daily bonus and streak', () {
    test('first claim starts a streak of 1 and pays 5', () {
      final r = engine.claimDaily(const Wallet(), today: '2026-11-28', yesterday: '2026-11-27');
      expect(r.coinsEarned, 5);
      expect(r.wallet.streak, 1);
      expect(r.wallet.lastDailyClaim, '2026-11-28');
    });

    test('only one claim per day', () {
      final w = const Wallet(streak: 1, lastDailyClaim: '2026-11-28');
      expect(engine.canClaimDaily(w, '2026-11-28'), isFalse);
      expect(engine.claimDaily(w, today: '2026-11-28', yesterday: '2026-11-27').coinsEarned, 0);
    });

    test('claiming the next day grows the streak; a missed day resets it', () {
      final w = const Wallet(streak: 1, lastDailyClaim: '2026-11-27');
      expect(engine.claimDaily(w, today: '2026-11-28', yesterday: '2026-11-27').wallet.streak, 2);
      final missed = const Wallet(streak: 5, lastDailyClaim: '2026-11-20');
      expect(engine.claimDaily(missed, today: '2026-11-28', yesterday: '2026-11-27').wallet.streak, 1);
    });

    test('day 3 pays 15 and unlocks "On a roll"', () {
      final w = const Wallet(streak: 2, lastDailyClaim: '2026-11-27');
      final r = engine.claimDaily(w, today: '2026-11-28', yesterday: '2026-11-27');
      expect(r.coinsEarned, 15 + 25);
      expect(r.newAchievements.single.id, 'streak_3');
    });

    test('daily coins stop growing after 7 days', () {
      expect(engine.dailyCoins(7), 35);
      expect(engine.dailyCoins(20), 35);
    });
  });

  group('levels', () {
    test('ladder: level 2 at 100 XP, level 3 at 250, level 4 at 450', () {
      expect(LevelInfo.fromXp(0).level, 1);
      expect(LevelInfo.fromXp(99).level, 1);
      expect(LevelInfo.fromXp(100).level, 2);
      expect(LevelInfo.fromXp(250).level, 3);
      final l = LevelInfo.fromXp(300);
      expect(l.level, 3);
      expect(l.xpIntoLevel, 50);
      expect(l.xpForNextLevel, 200);
      expect(l.progress, 0.25);
    });
  });

  test('wallet survives a JSON round trip and ignores junk', () {
    const w = Wallet(coins: 12, xp: 40, streak: 2, lastDailyClaim: '2026-11-28', achievements: {'first_win'});
    final back = Wallet.fromJson(jsonDecode(jsonEncode(w.toJson())) as Map<String, dynamic>);
    expect(back.coins, 12);
    expect(back.achievements, {'first_win'});
    expect(Wallet.fromJson({'coins': 'oops'}).coins, 0);
  });

  test('rules load from assets/config/rewards.json', () {
    final json = jsonDecode(File('assets/config/rewards.json').readAsStringSync()) as Map<String, dynamic>;
    final rules = RewardRules.fromConfig(GameConfig.fromJson(json, Difficulty.normal));
    expect(rules.finishCoins, 10);
    expect(rules.hardMultiplier, 1.5);
    expect(rules.levelBaseXp, 100);
  });
}
