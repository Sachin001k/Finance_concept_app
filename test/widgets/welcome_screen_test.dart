import 'package:econplay/app/providers.dart';
import 'package:econplay/data/repositories/settings_repository.dart';
import 'package:econplay/features/welcome/welcome_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Welcome needs a nickname, then saves settings and goes Home', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final router = GoRouter(
      initialLocation: '/welcome',
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Text('HOME')),
        GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs))],
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    final button = find.widgetWithText(FilledButton, "Let's play");
    expect(tester.widget<FilledButton>(button).onPressed, isNull); // no name yet

    await tester.enterText(find.byType(TextField), 'Purvansh');
    await tester.tap(find.text('Hard'));
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('HOME'), findsOneWidget);
    expect(prefs.getString('player_name'), 'Purvansh');
    expect(prefs.getString('difficulty'), 'hard');
    expect(prefs.getBool('onboarded'), isTrue);
  });
}
