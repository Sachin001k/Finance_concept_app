import 'package:shared_preferences/shared_preferences.dart';

import '../../core/engine/game_config.dart';

/// The player's settings. Only a nickname is stored, and only on this phone.
class Settings {
  const Settings({this.playerName = '', this.difficulty = Difficulty.normal, this.onboarded = false});

  final String playerName;
  final Difficulty difficulty;

  /// True once the Welcome screen has been completed.
  final bool onboarded;

  Settings copyWith({String? playerName, Difficulty? difficulty, bool? onboarded}) => Settings(
    playerName: playerName ?? this.playerName,
    difficulty: difficulty ?? this.difficulty,
    onboarded: onboarded ?? this.onboarded,
  );
}

/// Reads and writes [Settings] using the phone's simple key–value storage.
class SettingsRepository {
  SettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _kName = 'player_name';
  static const _kDifficulty = 'difficulty';
  static const _kOnboarded = 'onboarded';

  Settings load() => Settings(
    playerName: _prefs.getString(_kName) ?? '',
    difficulty: Difficulty.fromName(_prefs.getString(_kDifficulty)),
    onboarded: _prefs.getBool(_kOnboarded) ?? false,
  );

  Future<void> save(Settings s) async {
    await _prefs.setString(_kName, s.playerName);
    await _prefs.setString(_kDifficulty, s.difficulty.name);
    await _prefs.setBool(_kOnboarded, s.onboarded);
  }
}
