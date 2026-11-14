import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'data/db/app_database.dart';
import 'data/repositories/memory_session_repository.dart';
import 'data/repositories/session_repository.dart';
import 'data/repositories/settings_repository.dart';

/// App start: open storage, tidy up interrupted games, then show the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final prefs = await SharedPreferences.getInstance();

  // On a phone, games are saved in SQLite. In the browser preview SQLite isn't
  // available, so games are kept in memory only (gone on page refresh).
  final SessionRepository sessions = kIsWeb
      ? MemorySessionRepository()
      : SessionRepository(await AppDatabase.open());

  // Games left unfinished when the app was closed count as abandoned (DESIGN §8.1).
  await sessions.markUnfinishedAsAbandoned();

  runApp(
    ProviderScope(
      overrides: [
        sessionRepositoryProvider.overrideWithValue(sessions),
        settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
      ],
      child: const EconPlayApp(),
    ),
  );
}
