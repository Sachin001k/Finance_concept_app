import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/engine/play_review.dart';

/// The latest "optimized answer" for one game, plus the player's best
/// optimality score in that game so far.
class SavedReview {
  const SavedReview({required this.latest, required this.bestOptimality});

  final PlayReview latest;
  final double bestOptimality;
}

/// Saves each player's latest optimized answer per game on the phone, so it
/// can be opened again from Home after the Results screen is gone.
///
/// Like coins, every player (guest or account) has their own copy.
/// Without [SharedPreferences] (in tests) it keeps them in memory.
class ReviewRepository {
  ReviewRepository([this._prefs]);

  final SharedPreferences? _prefs;
  final Map<String, String> _memory = {};

  String _key(String owner, String gameId) => 'review_v1_${owner}_$gameId';

  String? _read(String key) => _prefs == null ? _memory[key] : _prefs.getString(key);

  /// The saved review of [gameId], or null if the game hasn't been finished yet.
  SavedReview? load(String owner, String gameId) {
    final raw = _read(_key(owner, gameId));
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      final latest = json['latest'];
      if (latest is! Map<String, dynamic>) return null;
      final best = json['best'];
      return SavedReview(latest: PlayReview.fromJson(latest), bestOptimality: best is num ? best.toDouble() : 0);
    } catch (_) {
      return null; // a damaged save is treated as "not played yet"
    }
  }

  /// Saves [review] as the latest for its game, keeping the best optimality seen.
  Future<SavedReview> save(String owner, PlayReview review) async {
    final before = load(owner, review.gameId);
    final best = before == null || review.optimality > before.bestOptimality
        ? review.optimality
        : before.bestOptimality;
    final raw = jsonEncode({'latest': review.toJson(), 'best': best});
    final key = _key(owner, review.gameId);
    if (_prefs == null) {
      _memory[key] = raw;
    } else {
      await _prefs.setString(key, raw);
    }
    return SavedReview(latest: review, bestOptimality: best);
  }

  /// Settings → Reset data: forget every saved review of [owner].
  Future<void> clear(String owner) async {
    final prefix = 'review_v1_${owner}_';
    if (_prefs == null) {
      _memory.removeWhere((k, _) => k.startsWith(prefix));
      return;
    }
    for (final k in _prefs.getKeys().where((k) => k.startsWith(prefix)).toList()) {
      await _prefs.remove(k);
    }
  }
}
