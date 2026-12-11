import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/engine/game_config.dart';
import '../../core/registry/game_registry.dart';
import '../../shared/application/game_controller.dart';
import '../../shared/application/review_controller.dart';
import '../../shared/application/rewards_controller.dart';

/// Builds a game's play screen. Each game registers its builder in
/// `lib/app/router.dart` (`playScreens`).
typedef PlayScreenBuilder = Widget Function(BuildContext context);

/// Starts a new session for [entry], then shows the game's own play screen.
///
/// It also watches for the end of the game and moves to the Results screen,
/// so individual games don't need to handle navigation.
class GamePlayHost extends ConsumerStatefulWidget {
  const GamePlayHost({super.key, required this.entry, required this.builder});

  final GameEntry entry;
  final PlayScreenBuilder builder;

  @override
  ConsumerState<GamePlayHost> createState() => _GamePlayHostState();
}

class _GamePlayHostState extends ConsumerState<GamePlayHost> {
  bool _ready = false;

  /// The difficulty this session is played on (needed for the coin multiplier).
  Difficulty _difficulty = Difficulty.normal;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final difficulty = ref.read(settingsProvider).difficulty;
    _difficulty = difficulty;
    final config = await ref.read(configLoaderProvider).load(widget.entry.configAsset, difficulty);
    await ref.read(gameControllerProvider.notifier).start(game: widget.entry.game, config: config);
    if (mounted) setState(() => _ready = true);
  }

  /// The game just ended: work out the optimized answer, pay out coins (both
  /// saved before we leave), then show Results.
  Future<void> _finish(ControllerState s) async {
    double? optimality;
    try {
      final review = widget.entry.game.reviewFor(s.history);
      optimality = review.optimality;
      await ref.read(savedReviewsProvider.notifier).save(s.sessionId, review);
    } catch (e) {
      // The optimized answer is a bonus: never stop the player seeing results.
      debugPrint('Could not work out the optimized answer: $e');
    }
    try {
      await ref
          .read(walletProvider.notifier)
          .recordGame(
            sessionId: s.sessionId,
            gameId: s.gameId,
            outcome: s.outcome!,
            difficulty: _difficulty,
            seed: s.seed,
            turnsPlayed: s.history.length - 1,
            optimality: optimality,
          );
    } catch (e) {
      // Rewards must never stop the player seeing their results.
      debugPrint('Could not record rewards: $e');
    }
    if (mounted) context.go('/game/${s.gameId}/results/${s.sessionId}');
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(gameControllerProvider, (prev, next) {
      if (next?.outcome != null && prev?.outcome == null) {
        _finish(next!);
      }
    });
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return widget.builder(context);
  }
}
