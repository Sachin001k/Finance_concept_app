import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/engine/econ_game.dart';
import '../../core/engine/game_config.dart';
import '../../core/engine/game_outcome.dart';
import '../../core/engine/game_state.dart';
import '../../core/engine/turn_result.dart';
import '../../core/random/random_source.dart';
import '../../data/models/session_record.dart';
import '../../data/models/turn_record.dart';

/// Everything the play screen needs to draw the game in progress.
class ControllerState {
  const ControllerState({
    required this.sessionId,
    required this.gameId,
    required this.seed,
    required this.history,
    this.lastResult,
    this.outcome,
    this.error,
  });

  final String sessionId;
  final String gameId;
  final int seed;

  /// Every state so far: history.first is the start, history.last is now.
  final List<GameState> history;
  final TurnResult<GameState>? lastResult;

  /// Set when the game is over.
  final GameOutcome? outcome;

  /// A message to show the player (e.g. an invalid move). Cleared after showing.
  final String? error;

  GameState get current => history.last;
  bool get isOver => outcome != null;

  ControllerState copyWith({
    List<GameState>? history,
    TurnResult<GameState>? lastResult,
    GameOutcome? outcome,
    String? error,
    bool clearError = false,
  }) => ControllerState(
    sessionId: sessionId,
    gameId: gameId,
    seed: seed,
    history: history ?? this.history,
    lastResult: lastResult ?? this.lastResult,
    outcome: outcome ?? this.outcome,
    error: clearError ? null : (error ?? this.error),
  );
}

/// The one controller that runs any game (DESIGN.md §6.2).
///
/// The play screen calls [start] once, then [submit] for every decision. The
/// controller checks the move, asks the game for the next state, saves the
/// turn to the database and, when the game ends, works out the outcome.
final gameControllerProvider = NotifierProvider<GameController, ControllerState?>(GameController.new);

class GameController extends Notifier<ControllerState?> {
  EconGame<GameState, PlayerAction>? _game;
  RandomSource? _rng;
  bool _busy = false;

  /// The game currently being played (null before [start]).
  EconGame<GameState, PlayerAction>? get game => _game;

  @override
  ControllerState? build() => null;

  /// Starts a new session. Pass [seed] to replay an exact game.
  Future<void> start({
    required EconGame<GameState, PlayerAction> game,
    required GameConfig config,
    int? seed,
  }) async {
    final settings = ref.read(settingsProvider);
    final s = seed ?? DateTime.now().millisecondsSinceEpoch % 1000000000;
    final rng = SeededRandom(s);
    final initial = game.initialState(config, rng);

    _game = game;
    _rng = rng;

    String sessionId;
    String? error;
    try {
      sessionId = await ref
          .read(sessionRepositoryProvider)
          .startSession(
            SessionMeta(
              gameId: game.info.id,
              playerName: settings.playerName,
              difficulty: config.difficulty,
              seed: s,
              appVersion: kAppVersion,
            ),
          );
    } catch (e) {
      // Saving failed: still let them play, just without a record.
      sessionId = 'unsaved';
      error = 'Could not save this game, but you can still play.';
    }

    state = ControllerState(
      sessionId: sessionId,
      gameId: game.info.id,
      seed: s,
      history: [initial],
      error: error,
    );
  }

  /// Plays one turn with the player's [action].
  Future<void> submit(PlayerAction action) async {
    final current = state;
    final game = _game;
    final rng = _rng;
    // 1. Ignore input if no game is running, it is over, or a turn is still saving.
    if (current == null || game == null || rng == null || current.isOver || _busy) return;
    _busy = true;
    try {
      // 2. Check the move is legal.
      final check = game.validate(current.current, action);
      if (!check.isValid) {
        state = current.copyWith(error: check.message);
        return;
      }

      // 3–4. Play the turn and remember the new state.
      final result = game.applyTurn(current.current, action, rng);
      final history = [...current.history, result.state];
      GameOutcome? outcome;
      if (result.state.isOver) outcome = game.evaluate(result.state);
      var next = current.copyWith(history: history, lastResult: result, clearError: true);

      // 5–6. Save the turn (and the outcome). 7. Saving errors never stop the game.
      final repo = ref.read(sessionRepositoryProvider);
      if (current.sessionId != 'unsaved') {
        try {
          await repo.logTurn(
            TurnRecord(
              sessionId: current.sessionId,
              turnNo: history.length - 1,
              action: action.toJson(),
              state: game.toLog(result.state),
              events: [for (final e in result.events) e.toJson()],
              createdAt: DateTime.now(),
            ),
          );
          if (outcome != null) await repo.endSession(current.sessionId, outcome);
        } catch (e) {
          next = next.copyWith(error: 'Could not save this turn.');
        }
      }
      state = outcome == null ? next : next.copyWith(outcome: outcome);
      if (outcome != null) ref.invalidate(progressProvider);
    } finally {
      _busy = false;
    }
  }

  /// The player quit early: record it as abandoned (no score).
  Future<void> abandon() async {
    final current = state;
    if (current == null || current.isOver) return;
    if (current.sessionId != 'unsaved') {
      try {
        await ref
            .read(sessionRepositoryProvider)
            .endSession(
              current.sessionId,
              const GameOutcome(type: OutcomeType.abandoned, score: 0, summary: '', learningLine: ''),
            );
      } catch (_) {
        // Not worth bothering the player; launch will mark it abandoned anyway.
      }
    }
    state = null;
  }

  /// Call after showing [ControllerState.error] so it is not shown twice.
  void clearError() {
    final current = state;
    if (current?.error != null) state = current!.copyWith(clearError: true);
  }
}
