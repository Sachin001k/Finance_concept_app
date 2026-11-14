import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../core/engine/game_outcome.dart';
import '../db/app_database.dart';
import '../models/session_record.dart';
import '../models/turn_record.dart';

/// Saves and loads game sessions and turns.
///
/// The rest of the app never writes SQL; it asks this class instead. That way
/// we could change how data is stored later without touching the games.
class SessionRepository {
  SessionRepository(this._database, {DateTime Function()? clock, Uuid? uuid})
    : _clock = clock ?? DateTime.now,
      _uuid = uuid ?? const Uuid();

  final AppDatabase _database;
  final DateTime Function() _clock;
  final Uuid _uuid;

  Database get _db => _database.db;

  /// Creates a new session row and returns its id.
  Future<String> startSession(SessionMeta meta) async {
    final id = _uuid.v4();
    await _db.insert('sessions', {
      'id': id,
      'game_id': meta.gameId,
      'player_name': meta.playerName,
      'difficulty': meta.difficulty.name,
      'seed': meta.seed,
      'app_version': meta.appVersion,
      'started_at': _clock().millisecondsSinceEpoch,
      'turns_played': 0,
    });
    return id;
  }

  /// Saves one turn and updates the session's turn counter, all-or-nothing.
  Future<void> logTurn(TurnRecord record) async {
    await _db.transaction((txn) async {
      await txn.insert('turns', record.toRow());
      await txn.update(
        'sessions',
        {'turns_played': record.turnNo},
        where: 'id = ?',
        whereArgs: [record.sessionId],
      );
    });
  }

  /// Marks a session as finished with its outcome and score.
  Future<void> endSession(String id, GameOutcome outcome) async {
    await _db.update(
      'sessions',
      {'ended_at': _clock().millisecondsSinceEpoch, 'outcome': outcome.type.name, 'score': outcome.score},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Any session with no outcome was interrupted (app closed mid-game).
  /// Called once at launch; returns how many sessions were marked.
  Future<int> markUnfinishedAsAbandoned() => _db.update('sessions', {
    'outcome': OutcomeType.abandoned.name,
    'ended_at': _clock().millisecondsSinceEpoch,
  }, where: 'outcome IS NULL');

  /// All sessions of one game, oldest first.
  Future<List<SessionRecord>> sessionsFor(String gameId) async {
    final rows = await _db.query(
      'sessions',
      where: 'game_id = ?',
      whereArgs: [gameId],
      orderBy: 'started_at ASC',
    );
    return rows.map(SessionRecord.fromRow).toList();
  }

  /// All turns of one session, in order.
  Future<List<TurnRecord>> turnsFor(String sessionId) async {
    final rows = await _db.query(
      'turns',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'turn_no ASC',
    );
    return rows.map(TurnRecord.fromRow).toList();
  }

  /// Played / best score / won, for every game, for the Home screen cards.
  /// Only finished games (won or lost) count.
  Future<Map<String, GameProgress>> progressByGame() async {
    final rows = await _db.rawQuery('''
      SELECT game_id,
             COUNT(*) AS played,
             MAX(score) AS best,
             SUM(CASE WHEN outcome = 'win' THEN 1 ELSE 0 END) AS wins
      FROM sessions
      WHERE outcome IN ('win', 'lose')
      GROUP BY game_id''');
    return {
      for (final r in rows)
        r['game_id']! as String: GameProgress(
          played: r['played']! as int,
          bestScore: (r['best'] as num?)?.toDouble(),
          won: ((r['wins'] as int?) ?? 0) > 0,
        ),
    };
  }

  /// Deletes every session and turn (Settings → Reset data).
  Future<void> clearAll() async {
    await _db.transaction((txn) async {
      await txn.delete('turns');
      await txn.delete('sessions');
    });
  }
}
