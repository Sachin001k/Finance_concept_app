import 'package:econplay/core/engine/chart_series.dart';
import 'package:econplay/core/engine/econ_game.dart';
import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/engine/game_info.dart';
import 'package:econplay/core/engine/game_outcome.dart';
import 'package:econplay/core/engine/game_state.dart';
import 'package:econplay/core/engine/play_review.dart';
import 'package:econplay/core/engine/turn_result.dart';
import 'package:econplay/core/engine/validation_result.dart';
import 'package:econplay/core/random/random_source.dart';

/// A tiny fake game used to test the engine plumbing: add 1–3 each turn,
/// reach the target within [maxTurns] to win.
class CounterState extends GameState {
  const CounterState({required this.turn, required this.total, required this.maxTurns, required this.target});

  @override
  final int turn;
  final int total;
  final int maxTurns;
  final int target;

  @override
  bool get isOver => turn >= maxTurns || total >= target;
}

class AddAction extends PlayerAction {
  const AddAction(this.amount);
  final int amount;
  @override
  Map<String, dynamic> toJson() => {'amount': amount};
}

class CounterGame extends EconGame<CounterState, AddAction> {
  const CounterGame();

  @override
  GameInfo get info => const GameInfo(
    id: 'counter',
    title: 'Counter',
    pitch: '',
    econConcept: '',
    mathConcept: '',
    engConcept: '',
    difficulty: 1,
    iconName: '',
  );

  @override
  CounterState initialState(GameConfig config, RandomSource rng) => CounterState(
    turn: 0,
    total: 0,
    maxTurns: config.integer('maxTurns', fallback: 3),
    target: config.integer('target', fallback: 6),
  );

  @override
  ValidationResult validate(CounterState state, AddAction action) => action.amount >= 1 && action.amount <= 3
      ? const ValidationResult.ok()
      : const ValidationResult.invalid('Add 1 to 3');

  @override
  TurnResult<CounterState> applyTurn(CounterState state, AddAction action, RandomSource rng) => TurnResult(
    state: CounterState(
      turn: state.turn + 1,
      total: state.total + action.amount,
      maxTurns: state.maxTurns,
      target: state.target,
    ),
  );

  @override
  GameOutcome evaluate(CounterState state) => GameOutcome(
    type: state.total >= state.target ? OutcomeType.win : OutcomeType.lose,
    score: state.total.toDouble(),
    summary: 'Total ${state.total}',
    learningLine: 'Counting!',
  );

  @override
  PlayReview review(List<CounterState> history) => PlayReview(
    gameId: 'counter',
    yourScore: history.last.total.toDouble(),
    bestScore: (history.last.maxTurns * 3).toDouble(),
    howBestWasFound: 'Add 3 every turn.',
    bestPlan: 'Add 3 every turn.',
    steps: const [],
    tips: const [],
    lesson: '',
  );

  @override
  List<ChartSeries> charts(List<CounterState> history) => [
    ChartSeries(
      id: 'total',
      label: 'Total',
      points: [for (final s in history) ChartPoint(s.turn.toDouble(), s.total.toDouble())],
    ),
  ];

  @override
  Map<String, dynamic> toLog(CounterState state) => {'turn': state.turn, 'total': state.total};
}
