import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/registry/game_registry.dart';
import '../../shared/application/game_controller.dart';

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

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final difficulty = ref.read(settingsProvider).difficulty;
    final config = await ref.read(configLoaderProvider).load(widget.entry.configAsset, difficulty);
    await ref.read(gameControllerProvider.notifier).start(game: widget.entry.game, config: config);
    if (mounted) setState(() => _ready = true);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(gameControllerProvider, (prev, next) {
      if (next?.outcome != null && prev?.outcome == null) {
        context.go('/game/${next!.gameId}/results/${next.sessionId}');
      }
    });
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return widget.builder(context);
  }
}
