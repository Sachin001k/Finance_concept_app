import 'package:uuid/uuid.dart';

import '../../core/engine/game_outcome.dart';
import '../models/session_record.dart';
import '../models/turn_record.dart';
import 'session_repository.dart';

/// Keeps sessions in memory only (lost when the page/app closes).
///
/// Used for the browser preview (`flutter run -d chrome`), because SQLite
/// (`sqflite`) only works on phones. Same methods as [SessionRepository].
class MemorySessionRepository implements SessionRepository {
  final _sessions = <String, SessionRecord>{};
  final _turns = <TurnRecord>[];
  final _uuid = const Uuid();

  @override
  Future<String> startSession(SessionMeta meta) async {
    final id = _uuid.v4();
    _sessions[id] = SessionRecord(
      id: id,
      gameId: meta.gameId,
      playerName: meta.playerName,
      difficulty: meta.difficulty,
      seed: meta.seed,
      appVersion: meta.appVersion,
      startedAt: DateTime.now(),
    );
    return id;
  }

  @override
  Future<void> logTurn(TurnRecord record) async {
    _turns.add(record);
    final s = _sessions[record.sessionId];
    if (s != null) _sessions[s.id] = _copy(s, turnsPlayed: record.turnNo);
  }

  @override
  Future<void> endSession(String id, GameOutcome outcome) async {
    final s = _sessions[id];
    if (s != null) {
      _sessions[id] = _copy(s, endedAt: DateTime.now(), outcome: outcome.type, score: outcome.score);
    }
  }

  @override
  Future<int> markUnfinishedAsAbandoned() async {
    final open = _sessions.values.where((s) => s.outcome == null).toList();
    for (final s in open) {
      _sessions[s.id] = _copy(s, outcome: OutcomeType.abandoned, endedAt: DateTime.now());
    }
    return open.length;
  }

  @override
  Future<List<SessionRecord>> sessionsFor(String gameId) async =>
      _sessions.values.where((s) => s.gameId == gameId).toList()
        ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  @override
  Future<List<TurnRecord>> turnsFor(String sessionId) async =>
      _turns.where((t) => t.sessionId == sessionId).toList()..sort((a, b) => a.turnNo.compareTo(b.turnNo));

  @override
  Future<Map<String, GameProgress>> progressByGame() async {
    final result = <String, GameProgress>{};
    for (final s in _sessions.values.where((s) => s.isFinished)) {
      final p = result[s.gameId] ?? const GameProgress();
      final best = p.bestScore;
      result[s.gameId] = GameProgress(
        played: p.played + 1,
        bestScore: best == null || (s.score ?? 0) > best ? s.score : best,
        won: p.won || s.outcome == OutcomeType.win,
      );
    }
    return result;
  }

  @override
  Future<void> clearAll() async {
    _sessions.clear();
    _turns.clear();
  }

  SessionRecord _copy(
    SessionRecord s, {
    DateTime? endedAt,
    OutcomeType? outcome,
    double? score,
    int? turnsPlayed,
  }) => SessionRecord(
    id: s.id,
    gameId: s.gameId,
    playerName: s.playerName,
    difficulty: s.difficulty,
    seed: s.seed,
    appVersion: s.appVersion,
    startedAt: s.startedAt,
    endedAt: endedAt ?? s.endedAt,
    outcome: outcome ?? s.outcome,
    score: score ?? s.score,
    turnsPlayed: turnsPlayed ?? s.turnsPlayed,
  );
}
