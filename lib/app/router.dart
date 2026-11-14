import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/home/home_screen.dart';
import '../features/placeholder/coming_soon_screen.dart';
import '../features/play/game_play_host.dart';
import '../features/results/results_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/welcome/welcome_screen.dart';
import '../games/island_choices/domain/island_choices_game.dart';
import '../games/island_choices/presentation/island_choices_screen.dart';
import 'providers.dart';

/// Game id → its play screen. Add one line per game when its sprint is done:
/// `'island_choices': (_) => const IslandChoicesScreen(),`
final Map<String, PlayScreenBuilder> playScreens = {IslandChoicesGame.id: (_) => const IslandChoicesScreen()};

/// All the app's pages (DESIGN.md §4.3).
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    // First run: send the player to Welcome until they have a nickname.
    redirect: (context, state) {
      final onboarded = ref.read(settingsProvider).onboarded;
      if (!onboarded && state.matchedLocation != '/welcome') return '/welcome';
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(
        path: '/data',
        builder: (_, _) => const ComingSoonScreen(title: 'Data Detective', sprint: 'S5'),
      ),
      GoRoute(
        path: '/glossary',
        builder: (_, _) => const ComingSoonScreen(title: 'Glossary', sprint: 'S5'),
      ),
      GoRoute(
        path: '/game/:gameId/intro',
        builder: (context, state) {
          final id = state.pathParameters['gameId']!;
          // Concept cards arrive in S1; until then, go straight to play.
          return ComingSoonScreen(
            title: 'How it works',
            sprint: 'S1',
            child: FilledButton(
              onPressed: () => context.pushReplacement('/game/$id/play'),
              child: const Text('Start game'),
            ),
          );
        },
      ),
      GoRoute(
        path: '/game/:gameId/play',
        builder: (context, state) {
          final id = state.pathParameters['gameId']!;
          final entry = ref.read(gameRegistryProvider).byId(id);
          final builder = playScreens[id];
          if (entry == null || builder == null) {
            return const ComingSoonScreen(title: 'Game', sprint: 'a later');
          }
          // A new key each visit, so "Play again" always starts a fresh session.
          return GamePlayHost(key: UniqueKey(), entry: entry, builder: builder);
        },
      ),
      GoRoute(
        path: '/game/:gameId/results/:sessionId',
        builder: (_, state) => ResultsScreen(
          gameId: state.pathParameters['gameId']!,
          sessionId: state.pathParameters['sessionId']!,
        ),
      ),
    ],
  );
});
