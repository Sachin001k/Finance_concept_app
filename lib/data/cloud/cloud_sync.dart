import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/engine/game_config.dart';
import '../../core/engine/game_outcome.dart';
import '../../core/rewards/wallet.dart';

/// A finished game, ready to upload to the `game_sessions` table.
class SessionUpload {
  const SessionUpload({
    required this.sessionId,
    required this.gameId,
    required this.difficulty,
    required this.seed,
    required this.outcome,
    required this.score,
    required this.turnsPlayed,
    required this.coinsEarned,
    required this.endedAt,
    this.optimality,
  });

  final String sessionId;
  final String gameId;
  final Difficulty difficulty;
  final int seed;
  final OutcomeType outcome;
  final double score;
  final int turnsPlayed;
  final int coinsEarned;
  final DateTime endedAt;

  /// How close to the best possible play the game was, 0–100 (null if unknown).
  final double? optimality;
}

/// One row of the leaderboard.
class LeaderboardRow {
  const LeaderboardRow({required this.nickname, required this.xp, required this.gamesWon, required this.isMe});

  final String nickname;
  final int xp;
  final int gamesWon;
  final bool isMe;
}

/// Copies the player's progress to the cloud (only when they have an account).
///
/// The phone is always the main copy: games are saved in SQLite first, and
/// uploading is a bonus. If the internet is down, uploads are skipped and the
/// game carries on normally.
abstract class CloudSync {
  /// Reads the account's saved wallet, or null if none or offline.
  Future<Wallet?> pullWallet(String userId);

  /// Saves the wallet (coins, XP, streak, badges) to the account's profile.
  Future<void> pushWallet(String userId, String nickname, Wallet wallet);

  /// Saves one finished game.
  Future<void> pushSession(String userId, SessionUpload s);

  /// Top players by XP (nicknames only). Empty if offline.
  Future<List<LeaderboardRow>> leaderboard(String userId);
}

/// Used for guests and when Supabase isn't configured: does nothing.
class NoCloudSync implements CloudSync {
  const NoCloudSync();

  @override
  Future<Wallet?> pullWallet(String userId) async => null;

  @override
  Future<void> pushWallet(String userId, String nickname, Wallet wallet) async {}

  @override
  Future<void> pushSession(String userId, SessionUpload s) async {}

  @override
  Future<List<LeaderboardRow>> leaderboard(String userId) async => const [];
}

/// Talks to the Supabase tables created by `supabase/schema.sql`.
/// Row-level security there makes sure each player can only touch their own rows.
class SupabaseCloudSync implements CloudSync {
  SupabaseCloudSync(this._client);

  final SupabaseClient _client;

  @override
  Future<Wallet?> pullWallet(String userId) async {
    try {
      final row = await _client.from('profiles').select().eq('id', userId).maybeSingle();
      if (row == null) return null;
      return Wallet.fromJson({
        'coins': row['coins'],
        'xp': row['xp'],
        'streak': row['streak'],
        'lastDailyClaim': row['last_daily_claim'],
        'achievements': row['achievements'],
        'gamesWon': row['games_won'],
        'gamesFinished': row['games_finished'],
        'hardWins': row['hard_wins'],
      });
    } catch (e) {
      debugPrint('CloudSync.pullWallet failed: $e');
      return null;
    }
  }

  @override
  Future<void> pushWallet(String userId, String nickname, Wallet w) async {
    try {
      await _client.from('profiles').upsert({
        'id': userId,
        'nickname': nickname,
        'coins': w.coins,
        'xp': w.xp,
        'streak': w.streak,
        'last_daily_claim': w.lastDailyClaim,
        'achievements': w.achievements.toList(),
        'games_won': w.gamesWon.toList(),
        'games_finished': w.gamesFinished,
        'hard_wins': w.hardWins,
      });
    } catch (e) {
      debugPrint('CloudSync.pushWallet failed: $e');
    }
  }

  @override
  Future<void> pushSession(String userId, SessionUpload s) async {
    final row = {
      'id': s.sessionId,
      'user_id': userId,
      'game_id': s.gameId,
      'difficulty': s.difficulty.name,
      'seed': s.seed,
      'outcome': s.outcome.name,
      'score': s.score,
      'turns_played': s.turnsPlayed,
      'coins_earned': s.coinsEarned,
      'ended_at': s.endedAt.toUtc().toIso8601String(),
    };
    try {
      await _client.from('game_sessions').upsert({...row, 'optimality': s.optimality});
    } catch (e) {
      // An older database without the `optimality` column (schema.sql not
      // re-run yet): still save the game without it.
      debugPrint('CloudSync.pushSession with optimality failed, retrying without: $e');
      try {
        await _client.from('game_sessions').upsert(row);
      } catch (e) {
        debugPrint('CloudSync.pushSession failed: $e');
      }
    }
  }

  @override
  Future<List<LeaderboardRow>> leaderboard(String userId) async {
    try {
      final rows = await _client.rpc('get_leaderboard', params: {'max_rows': 20}) as List<dynamic>;
      return [
        for (final r in rows.cast<Map<String, dynamic>>())
          LeaderboardRow(
            nickname: (r['nickname'] as String?) ?? 'Player',
            xp: (r['xp'] as num?)?.toInt() ?? 0,
            gamesWon: (r['games_won_count'] as num?)?.toInt() ?? 0,
            isMe: r['is_me'] == true,
          ),
      ];
    } catch (e) {
      debugPrint('CloudSync.leaderboard failed: $e');
      return const [];
    }
  }
}
