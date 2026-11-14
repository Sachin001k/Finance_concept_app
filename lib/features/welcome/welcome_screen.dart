import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/engine/game_config.dart';

/// First run only: pick a nickname and a difficulty.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _name = TextEditingController();
  Difficulty _difficulty = Difficulty.normal;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _canStart => _name.text.trim().isNotEmpty;

  Future<void> _start() async {
    final settings = ref.read(settingsProvider);
    await ref
        .read(settingsProvider.notifier)
        .update(settings.copyWith(playerName: _name.text.trim(), difficulty: _difficulty, onboarded: true));
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 32),
            Icon(Icons.auto_graph, size: 64, color: scheme.primary),
            const SizedBox(height: 16),
            Text('EconPlay', style: text.displaySmall, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'Learn economics by running islands, markets and banks.',
              style: text.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 40),
            TextField(
              controller: _name,
              maxLength: 20,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Your nickname',
                helperText: 'Saved only on this phone.',
                prefixIcon: Icon(Icons.person),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 24),
            Text('Difficulty', style: text.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<Difficulty>(
              segments: [for (final d in Difficulty.values) ButtonSegment(value: d, label: Text(d.label))],
              selected: {_difficulty},
              onSelectionChanged: (s) => setState(() => _difficulty = s.first),
            ),
            const SizedBox(height: 40),
            FilledButton.icon(
              onPressed: _canStart ? _start : null,
              icon: const Icon(Icons.play_arrow),
              label: const Text("Let's play"),
            ),
          ],
        ),
      ),
    );
  }
}
