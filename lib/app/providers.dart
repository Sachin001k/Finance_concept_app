import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/registry/game_registry.dart';
import '../data/config/config_loader.dart';
import '../data/models/session_record.dart';
import '../data/repositories/session_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../games/all_games.dart';

/// Version saved with every session (keep in step with pubspec.yaml).
const String kAppVersion = '0.1.0';

// The two providers below are filled in by main.dart once the database and
// settings storage are open (see `overrides` there). Tests fill them with
// in-memory versions.

final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => throw UnimplementedError('Overridden in main.dart'),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => throw UnimplementedError('Overridden in main.dart'),
);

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
