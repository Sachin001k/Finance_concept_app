import 'package:econplay/app/providers.dart';
import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/data/repositories/memory_session_repository.dart';
import 'package:econplay/data/repositories/settings_repository.dart';
import 'package:econplay/games/market_day/domain/market_day_game.dart';
import 'package:econplay/games/market_day/domain/market_state.dart';
import 'package:econplay/games/market_day/presentation/market_day_screen.dart';
import 'package:econplay/shared/application/game_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A quick check that the play screen draws and a round can be played.
void main() {
  testWidgets('Market Day screen shows the goal, a preview, and plays a round', (tester) async {
    SharedPreferences.setMockInitialValues({'player_name': 'Tester'});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sessionRepositoryProvider.overrideWithValue(MemorySessionRepository()),
        settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(gameControllerProvider.notifier)
        .start(game: const MarketDayGame(), config: const GameConfig.empty(Difficulty.normal), seed: 1);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: MarketDayScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Goal: average balance ≥ 80 to win'), findsOneWidget);
    expect(find.text('Round 1 of 8'), findsOneWidget);
    // Start price ₹20: Qd 60, Qs 30 → shortage 30 kg (scroll down to the preview).
    await tester.scrollUntilVisible(find.text('Shortage: 30 kg'), 200);
    expect(find.text('Shortage: 30 kg'), findsOneWidget);

    await tester.tap(find.text('Open the market at ₹20'));
    await tester.pumpAndSettle();
    expect(find.text('Round 1 results'), findsOneWidget);
    expect((container.read(gameControllerProvider)!.current as MarketState).results.single.balance, 50);
  });
}
