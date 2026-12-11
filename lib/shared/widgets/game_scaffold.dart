import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../application/game_controller.dart';

/// The frame every game's play screen sits in: title, turn counter, a quit
/// button that asks first, and a bottom area for the "End turn" button.
///
/// It also shows the controller's error messages (e.g. "Hours must add up to
/// 10") as a snackbar, so each game doesn't have to.
class GameScaffold extends ConsumerWidget {
  const GameScaffold({super.key, required this.title, required this.body, this.turnLabel, this.bottom});

  final String title;

  /// e.g. "Day 3 of 7".
  final String? turnLabel;
  final Widget body;

  /// Usually the main action button, pinned above the system navigation bar.
  final Widget? bottom;

  Future<void> _confirmQuit(BuildContext context, WidgetRef ref) async {
    final quit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quit this game?'),
        content: const Text('Your progress in this game will be lost.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep playing')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Quit')),
        ],
      ),
    );
    if (quit != true) return;
    await ref.read(gameControllerProvider.notifier).abandon();
    if (context.mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void showError(String error) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
      ref.read(gameControllerProvider.notifier).clearError();
    }

    ref.listen(gameControllerProvider.select((s) => s?.error), (_, error) {
      if (error != null) showError(error);
    });
    // An error set while the game was still starting (before this screen was
    // built) is shown once, right after the first frame.
    if (ref.read(gameControllerProvider)?.error != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        final error = ref.read(gameControllerProvider)?.error;
        if (error != null) showError(error);
      });
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmQuit(context, ref);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Quit game',
            icon: const Icon(Icons.close),
            onPressed: () => _confirmQuit(context, ref),
          ),
          title: Text(title, overflow: TextOverflow.ellipsis),
          actions: [
            if (turnLabel != null)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(turnLabel!, style: Theme.of(context).textTheme.labelLarge, maxLines: 1),
                  ),
                ),
              ),
          ],
        ),
        body: SafeArea(bottom: bottom == null, child: body),
        bottomNavigationBar: bottom == null
            ? null
            : SafeArea(
                child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: bottom),
              ),
      ),
    );
  }
}
