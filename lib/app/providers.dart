import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/registry/game_registry.dart';
import '../core/rewards/reward_engine.dart';
import '../data/auth/auth_service.dart';
import '../data/cloud/cloud_sync.dart';
import '../data/config/config_loader.dart';
import '../data/models/session_record.dart';
import '../data/repositories/rewards_repository.dart';
import '../data/repositories/session_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../games/all_games.dart';

/// Version saved with every session (keep in step with pubspec.yaml).
const String kAppVersion = '1.0.0';

/// The public privacy policy (hosted on TermsFeed). Google Play requires the
/// same link on the store listing and inside the app (Settings → Privacy policy).
const String kPrivacyPolicyUrl = 'https://www.termsfeed.com/live/6db6d12c-1d7d-4467-98b2-81265cd1e0e3';

// The two providers below are filled in by main.dart once the database and
// settings storage are open (see `overrides` there). Tests fill them with
// in-memory versions.

final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => throw UnimplementedError('Overridden in main.dart'),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => throw UnimplementedError('Overridden in main.dart'),
);

/// Coins are saved on the phone. Filled in by main.dart (tests use mock prefs).
final rewardsRepositoryProvider = Provider<RewardsRepository>(
  (ref) => throw UnimplementedError('Overridden in main.dart'),
);

/// Accounts. Without a Supabase URL/key at build time this is the offline
/// version, so only guest play is offered.
final authServiceProvider = Provider<AuthService>((ref) => const OfflineAuthService());

/// Uploads progress for signed-in players; does nothing for guests.
final cloudSyncProvider = Provider<CloudSync>((ref) => const NoCloudSync());

/// The reward numbers from `assets/config/rewards.json` (loaded in main.dart).
final rewardRulesProvider = Provider<RewardRules>((ref) => const RewardRules());

final configLoaderProvider = Provider<ConfigLoader>((ref) => ConfigLoader());

/// All playable games.
final gameRegistryProvider = Provider<GameRegistry>((ref) => GameRegistry(allGames));

/// The player's settings, readable from any screen.
final settingsProvider = NotifierProvider<SettingsController, Settings>(SettingsController.new);

class SettingsController extends Notifier<Settings> {
  @override
  Settings build() => ref.read(settingsRepositoryProvider).load();

  Future<void> update(Settings next) async {
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
  }
}

/// Played / best / won per game for the Home screen. Call
/// `ref.invalidate(progressProvider)` after a game ends to refresh it.
final progressProvider = FutureProvider<Map<String, GameProgress>>(
  (ref) => ref.read(sessionRepositoryProvider).progressByGame(),
);
