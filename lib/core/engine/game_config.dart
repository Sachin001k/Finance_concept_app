/// How hard the game is. Picked by the player in Settings.
enum Difficulty {
  easy,
  normal,
  hard;

  /// Reads a saved name back; anything unknown becomes [normal].
  static Difficulty fromName(String? name) {
    for (final d in values) {
      if (d.name == name) return d;
    }
    return normal;
  }

  String get label => switch (this) {
    easy => 'Easy',
    normal => 'Normal',
    hard => 'Hard',
  };
}

/// All the tunable numbers for one game, read from `assets/config/<game>.json`.
///
/// The JSON has a `base` block and one block per difficulty. The chosen
/// difficulty's numbers replace the base ones (see [GameConfig.fromJson]).
/// Games ask for numbers with [number], always giving a fallback, so a typo
/// in the JSON can never crash the app.
class GameConfig {
  const GameConfig({required this.difficulty, this.params = const {}, this.events = const []});

  /// A config with no numbers at all: every [number] call returns its fallback.
  const GameConfig.empty(Difficulty difficulty) : this(difficulty: difficulty);

  /// Builds a config from the decoded JSON file for the chosen [difficulty].
  factory GameConfig.fromJson(Map<String, dynamic> json, Difficulty difficulty) {
    final base = _asMap(json['base']);
    final byDifficulty = _asMap(json['difficulty']);
    final override = _asMap(byDifficulty[difficulty.name]);
    final rawEvents = json['events'];
    return GameConfig(
      difficulty: difficulty,
      params: _deepMerge(base, override),
      events: rawEvents is List ? [for (final e in rawEvents) _asMap(e)] : const [],
    );
  }

  final Difficulty difficulty;

  /// The merged numbers and switches (base + difficulty).
  final Map<String, dynamic> params;

  /// Raw event definitions from the JSON; each game decides how to use them.
  final List<Map<String, dynamic>> events;

  /// Reads a number. Dots go into nested blocks: number('rate.fish', fallback: 2)
  /// reads `{"rate": {"fish": 3}}` and returns 3.0.
  double number(String key, {required double fallback}) {
    final v = _lookup(key);
    return v is num ? v.toDouble() : fallback;
  }

  /// Reads a whole number (e.g. how many days), using [fallback] if missing.
  int integer(String key, {required int fallback}) {
    final v = _lookup(key);
    return v is num ? v.round() : fallback;
  }

  /// Reads a true/false switch (e.g. showCurves).
  bool flag(String key, {required bool fallback}) {
    final v = _lookup(key);
    return v is bool ? v : fallback;
  }

  Object? _lookup(String key) {
    Object? current = params;
    for (final part in key.split('.')) {
      if (current is Map && current.containsKey(part)) {
        current = current[part];
      } else {
        return null;
      }
    }
    return current;
  }

  static Map<String, dynamic> _asMap(Object? v) =>
      v is Map ? v.map((k, val) => MapEntry(k.toString(), val)) : <String, dynamic>{};

  /// Copies [base] then lays [override] on top. Nested blocks are merged too,
  /// so a difficulty can change just `rate.fish` and keep the other rates.
  static Map<String, dynamic> _deepMerge(Map<String, dynamic> base, Map<String, dynamic> override) {
    final result = Map<String, dynamic>.of(base);
    override.forEach((key, value) {
      final existing = result[key];
      result[key] = (existing is Map && value is Map) ? _deepMerge(_asMap(existing), _asMap(value)) : value;
    });
    return result;
  }
}
