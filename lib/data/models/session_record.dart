import '../../core/engine/game_config.dart';
import '../../core/engine/game_outcome.dart';

/// What we know when a session starts (before any turn is played).
class SessionMeta {
  const SessionMeta({
    required this.gameId,
    required this.playerName,
    required this.difficulty,
    required this.seed,
    required this.appVersion,
  });

  final String gameId;
  final String playerName;
  final Difficulty difficulty;
  final int seed;
  final String appVersion;
}

/// One row of the `sessions` table: one play-through of one game.
class SessionRecord {
  const SessionRecord({
    required this.id,
    required this.gameId,
    required this.playerName,
    required this.difficulty,
    required this.seed,
    required this.appVersion,
    required this.startedAt,
    this.endedAt,
    this.outcome,
    this.score,
    this.turnsPlayed = 0,
  });

  factory SessionRecord.fromRow(Map<String, Object?> row) => SessionRecord(
    id: row['id']! as String,
    gameId: row['game_id']! as String,
    playerName: row['player_name']! as String,
    difficulty: Difficulty.fromName(row['difficulty'] as String?),
    seed: row['seed']! as int,
    appVersion: row['app_version']! as String,
    startedAt: DateTime.fromMillisecondsSinceEpoch(row['started_at']! as int),
    endedAt: row['ended_at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(row['ended_at']! as int),
    outcome: OutcomeType.fromName(row['outcome'] as String?),
    score: (row['score'] as num?)?.toDouble(),
    turnsPlayed: row['turns_played']! as int,
  );

  final String id;
  final String gameId;
  final String playerName;
  final Difficulty difficulty;
  final int seed;
  final String appVersion;
  final DateTime startedAt;
  final DateTime? endedAt;
  final OutcomeType? outcome;
  final double? score;
  final int turnsPlayed;

  /// True for games that finished properly (won or lost) and so have a score.
  bool get isFinished => outcome == OutcomeType.win || outcome == OutcomeType.lose;
}

/// The numbers shown on a Home screen game card.
class GameProgress {
  const GameProgress({this.played = 0, this.bestScore, this.won = false});

  /// Finished sessions (won or lost).
  final int played;
  final double? bestScore;

  /// True if the player has won this game at least once.
  final bool won;
}
