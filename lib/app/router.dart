import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/login_screen.dart';
import '../features/auth/signup_screen.dart';
import '../features/glossary/glossary_screen.dart';
import '../features/home/home_screen.dart';
import '../features/intro/concept_intro_screen.dart';
import '../features/placeholder/coming_soon_screen.dart';
import '../features/play/game_play_host.dart';
import '../features/results/results_screen.dart';
import '../features/results/review_screen.dart';
import '../features/rewards/badges_screen.dart';
import '../features/rewards/leaderboard_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/welcome/welcome_screen.dart';
import '../games/central_bank/domain/central_bank_game.dart';
import '../games/central_bank/presentation/central_bank_screen.dart';
import '../games/island_choices/domain/island_choices_game.dart';
import '../games/island_choices/presentation/island_choices_screen.dart';
import '../games/market_day/domain/market_day_game.dart';
import '../games/market_day/presentation/market_day_screen.dart';
import '../games/startup_stall/domain/startup_stall_game.dart';
import '../games/startup_stall/presentation/startup_stall_screen.dart';
import '../games/two_island_trade/domain/two_island_trade_game.dart';
import '../games/two_island_trade/presentation/two_island_trade_screen.dart';
import 'providers.dart';

/// Game id → its play screen. Add one line per game when its sprint is done:
/// `'island_choices': (_) => const IslandChoicesScreen(),`
final Map<String, PlayScreenBuilder> playScreens = {
  IslandChoicesGame.id: (_) => const IslandChoicesScreen(),
  MarketDayGame.id: (_) => const MarketDayScreen(),
  StartupStallGame.id: (_) => const StartupStallScreen(),
  TwoIslandTradeGame.id: (_) => const TwoIslandTradeScreen(),
  CentralBankGame.id: (_) => const CentralBankScreen(),
};

/// All the app's pages (DESIGN.md §4.3).
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    // First run (or after logging out): start at Log in, where the player can
    // also choose to play as a guest (→ Welcome, to pick a nickname).
    // A build without Supabase keys has no accounts, so it skips the account
    // pages and goes straight to Welcome.
    redirect: (context, state) {
      final onboarded = ref.read(settingsProvider).onboarded;
      final online = ref.read(authServiceProvider).isConfigured;
      final where = state.matchedLocation;
      if (!online) {
        const accountPages = {'/login', '/signup', '/leaderboard'};
        if (!onboarded && where != '/welcome') return '/welcome';
        if (onboarded && accountPages.contains(where)) return '/';
        return null;
      }
      const open = {'/login', '/signup', '/welcome'};
      if (!onboarded && !open.contains(where)) return '/login';
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),
      GoRoute(path: '/badges', builder: (_, _) => const BadgesScreen()),
      GoRoute(path: '/leaderboard', builder: (_, _) => const LeaderboardScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(
        path: '/data',
        builder: (_, _) => const ComingSoonScreen(title: 'Data Detective', sprint: 'S5'),
      ),
      GoRoute(path: '/glossary', builder: (_, _) => const GlossaryScreen()),
      GoRoute(
        path: '/game/:gameId/intro',
        builder: (_, state) => ConceptIntroScreen(gameId: state.pathParameters['gameId']!),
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
      // The optimized answer of the game's last finished session (from Home).
      GoRoute(
        path: '/game/:gameId/review',
        builder: (_, state) => ReviewScreen(gameId: state.pathParameters['gameId']!),
      ),
      GoRoute(
        path: '/game/:gameId/results/:sessionId',
        builder: (_, state) =>
            ResultsScreen(gameId: state.pathParameters['gameId']!, sessionId: state.pathParameters['sessionId']!),
      ),
    ],
  );
});
