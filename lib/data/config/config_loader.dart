import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/engine/game_config.dart';

/// Loads a game's tunable numbers from `assets/config/<game>.json`.
///
/// If the file is missing or has a typo, it returns an empty config and logs
/// the problem. Every game has fallback numbers in code, so a bad edit by the
/// game designer makes the game use defaults instead of crashing.
class ConfigLoader {
  ConfigLoader({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  Future<GameConfig> load(String assetPath, Difficulty difficulty) async {
    try {
      final text = await _bundle.loadString(assetPath);
      final json = jsonDecode(text);
      if (json is! Map<String, dynamic>) {
        throw const FormatException('Config root must be a JSON object');
      }
      return GameConfig.fromJson(json, difficulty);
    } catch (e) {
      // debugPrint is safe in release builds (it is throttled, not shown to users).
      debugPrint('ConfigLoader: using defaults for $assetPath ($e)');
      return GameConfig.empty(difficulty);
    }
  }
}
