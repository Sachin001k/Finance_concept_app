import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/engine/game_outcome.dart';
import 'package:econplay/data/db/app_database.dart';
import 'package:econplay/data/models/session_record.dart';
import 'package:econplay/data/models/turn_record.dart';
import 'package:econplay/data/repositories/session_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late AppDatabase db;
  late SessionRepository repo;

  setUpAll(sqfliteFfiInit);
  setUp(() async {
    db = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    repo = SessionRepository(db, clock: () => DateTime(2026, 11, 14));
  });
  tearDown(() => db.close());

  SessionMeta meta(String game) => SessionMeta(
    gameId: game,
    playerName: 'Purvansh',
    difficulty: Difficulty.normal,
    seed: 123,
    appVersion: '0.1.0',
  );

  GameOutcome outcome(OutcomeType t, double score) =>
      GameOutcome(type: t, score: score, summary: '', learningLine: '');

  test('a full session is saved: start, turns, end', () async {
    final id = await repo.startSession(meta('market_day'));
    for (var t = 1; t <= 2; t++) {
      await repo.logTurn(
        TurnRecord(
          sessionId: id,
          turnNo: t,
          action: {'price': 30 + t},
          state: {'round': t},
          events: [
            {'id': 'festival'},
          ],
          createdAt: DateTime(2026, 11, 14),
        ),
      );
    }
    await repo.endSession(id, outcome(OutcomeType.win, 88));

    final s = (await repo.sessionsFor('market_day')).single;
    expect(s.seed, 123);
    expect(s.turnsPlayed, 2);
    expect(s.outcome, OutcomeType.win);
    expect(s.score, 88);

    final turns = await repo.turnsFor(id);
    expect(turns.map((t) => t.action['price']), [31, 32]);
    expect(turns.first.events.single['id'], 'festival');
  });

  test('unfinished sessions are marked abandoned on launch', () async {
    await repo.startSession(meta('island_choices'));
    final done = await repo.startSession(meta('island_choices'));
    await repo.endSession(done, outcome(OutcomeType.lose, 10));

    expect(await repo.markUnfinishedAsAbandoned(), 1);
    final outcomes = (await repo.sessionsFor('island_choices')).map((s) => s.outcome);
    expect(outcomes, containsAll([OutcomeType.abandoned, OutcomeType.lose]));
  });

  test('progress counts only finished games, with best score and won flag', () async {
    for (final (type, score) in [(OutcomeType.lose, 40.0), (OutcomeType.win, 85.0)]) {
      final id = await repo.startSession(meta('market_day'));
      await repo.endSession(id, outcome(type, score));
    }
    final abandoned = await repo.startSession(meta('market_day'));
    await repo.endSession(abandoned, outcome(OutcomeType.abandoned, 0));

    final p = (await repo.progressByGame())['market_day']!;
    expect(p.played, 2);
    expect(p.bestScore, 85);
    expect(p.won, isTrue);
  });

  test('clearAll deletes sessions and turns', () async {
    final id = await repo.startSession(meta('market_day'));
    await repo.logTurn(
      TurnRecord(sessionId: id, turnNo: 1, action: {}, state: {}, events: [], createdAt: DateTime(2026)),
    );
    await repo.clearAll();
    expect(await repo.sessionsFor('market_day'), isEmpty);
    expect(await repo.turnsFor(id), isEmpty);
  });
}
