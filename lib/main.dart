import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/env.dart';
import 'app/providers.dart';
import 'core/engine/game_config.dart';
import 'core/rewards/reward_engine.dart';
import 'data/config/config_loader.dart';
import 'data/auth/auth_service.dart';
import 'data/cloud/cloud_sync.dart';
import 'data/db/app_database.dart';
import 'data/repositories/memory_session_repository.dart';
import 'data/repositories/review_repository.dart';
import 'data/repositories/rewards_repository.dart';
import 'data/repositories/session_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'shared/application/review_controller.dart';
import 'shared/application/rewards_controller.dart';

/// App start: open storage, connect accounts (if set up), tidy up interrupted
/// games, then show the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final prefs = await SharedPreferences.getInstance();

  // On a phone, games are saved in SQLite. In the browser preview SQLite isn't
  // available, so games are kept in memory only (gone on page refresh).
  final SessionRepository sessions = kIsWeb ? MemorySessionRepository() : SessionRepository(await AppDatabase.open());

  // Games left unfinished when the app was closed count as abandoned (DESIGN §8.1).
  await sessions.markUnfinishedAsAbandoned();

  // Online accounts only work when the build was given a Supabase URL and key
  // (see env.example.json). Without them the app runs fully offline as before.
  AuthService auth = const OfflineAuthService();
  CloudSync cloud = const NoCloudSync();
  if (Env.hasSupabase) {
    try {
      await Supabase.initialize(url: Env.supabaseUrl, publishableKey: Env.supabaseAnonKey);
      auth = SupabaseAuthService(Supabase.instance.client);
      cloud = SupabaseCloudSync(Supabase.instance.client);
    } catch (e) {
      debugPrint('Supabase not available, continuing offline: $e');
    }
  }

  // Reward numbers come from JSON so they can be tuned like the games.
  final rewardsConfig = await ConfigLoader().load('assets/config/rewards.json', Difficulty.normal);

  final container = ProviderContainer(
    overrides: [
      sessionRepositoryProvider.overrideWithValue(sessions),
      settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
      rewardsRepositoryProvider.overrideWithValue(RewardsRepository(prefs)),
      reviewRepositoryProvider.overrideWithValue(ReviewRepository(prefs)),
      authServiceProvider.overrideWithValue(auth),
      cloudSyncProvider.overrideWithValue(cloud),
      rewardRulesProvider.overrideWithValue(RewardRules.fromConfig(rewardsConfig)),
    ],
  );

  // Pick up coins earned on another phone (runs in the background).
  unawaited(container.read(accountProvider.notifier).syncOnLaunch());

  runApp(UncontrolledProviderScope(container: container, child: const EconPlayApp()));
}
