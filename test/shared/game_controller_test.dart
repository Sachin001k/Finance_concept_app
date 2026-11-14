import 'package:econplay/app/providers.dart';
import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/engine/game_outcome.dart';
import 'package:econplay/data/db/app_database.dart';
import 'package:econplay/data/repositories/session_repository.dart';
import 'package:econplay/data/repositories/settings_repository.dart';
import 'package:econplay/shared/application/game_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/counter_game.dart';

void main() {
  late AppDatabase db;
  late SessionRepository repo;
  late ProviderContainer container;

  setUpAll(sqfliteFfiInit);
  setUp(() async {
    SharedPreferences.setMockInitialValues({'player_name': 'Purvansh'});
    db = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    repo = SessionRepository(db);
    container = ProviderContainer(
      overrides: [
        sessionRepositoryProvider.overrideWithValue(repo),
        settingsRepositoryProvider.overrideWithValue(
          SettingsRepository(await SharedPreferences.getInstance()),
        ),
      ],
    );
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  GameController controller() => container.read(gameControllerProvider.notifier);
  ControllerState state() => container.read(gameControllerProvider)!;

  Future<void> startGame() => controller().start(
    game: const CounterGame(),
    config: const GameConfig.empty(Difficulty.normal),
    seed: 99,
  );

  test('start creates a session with the seed and player name', () async {
    await startGame();
    expect(state().history, hasLength(1));
    final s = (await repo.sessionsFor('counter')).single;
    expect(s.seed, 99);
    expect(s.playerName, 'Purvansh');
  });

  test('an invalid move sets an error and does not change the game', () async {
    await startGame();
    await controller().submit(const AddAction(5));
    expect(state().error, 'Add 1 to 3');
    expect(state().history, hasLength(1));
    controller().clearError();
    expect(state().error, isNull);
  });

  test('each turn is logged; reaching the target wins and ends the session', () async {
    await startGame();
    await controller().submit(const AddAction(3));
    expect(state().outcome, isNull);
    await controller().submit(const AddAction(3));

    expect(state().outcome?.type, OutcomeType.win);
    expect(state().history, hasLength(3));

    final turns = await repo.turnsFor(state().sessionId);
    expect(turns.map((t) => t.state['total']), [3, 6]);
    final s = (await repo.sessionsFor('counter')).single;
    expect(s.outcome, OutcomeType.win);
    expect(s.score, 6);
    expect(s.turnsPlayed, 2);
  });

  test('input after the game is over is ignored', () async {
    await startGame();
    for (var i = 0; i < 3; i++) {
      await controller().submit(const AddAction(1));
    }
    expect(state().outcome?.type, OutcomeType.lose);
    await controller().submit(const AddAction(1));
    expect(state().history, hasLength(4));
  });

  test('abandon records the session as abandoned', () async {
    await startGame();
    await controller().abandon();
    expect(container.read(gameControllerProvider), isNull);
    expect((await repo.sessionsFor('counter')).single.outcome, OutcomeType.abandoned);
  });
}
