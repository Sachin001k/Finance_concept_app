import '../../../core/engine/game_config.dart';
import 'island.dart';

/// All the numbers for Two-Island Trade (DESIGN.md §7.4).
///
/// They come from `assets/config/two_island_trade.json`. The values after
/// `fallback:` are the defaults used if the JSON is missing a number.
class TradeRules {
  const TradeRules({
    this.a = const Island(id: 'A', name: 'Big Island', fishPerHour: 6, coconutsPerHour: 3, hours: 8),
    this.b = const Island(id: 'B', name: 'Small Island', fishPerHour: 1, coconutsPerHour: 2, hours: 8),
    this.maxTradeTries = 2,
    this.showHints = true,
  });

  factory TradeRules.fromConfig(GameConfig c) => TradeRules(
    a: _island(c, 'islandA', 'A', 'Big Island', fish: 6, coconuts: 3, hours: 8),
    b: _island(c, 'islandB', 'B', 'Small Island', fish: 1, coconuts: 2, hours: 8),
    maxTradeTries: c.integer('maxTradeTries', fallback: 2),
    showHints: c.flag('showHints', fallback: true),
  );

  /// Reads one island block, e.g. `"islandA": {"name": ..., "fishPerHour": 6, ...}`.
  static Island _island(
    GameConfig c,
    String key,
    String id,
    String defaultName, {
    required int fish,
    required int coconuts,
    required int hours,
  }) {
    // Rates below 1 would make no sense (and would divide by zero in the
    // opportunity cost), so anything smaller is pushed up to 1.
    final fishRate = c.integer('$key.fishPerHour', fallback: fish);
    final coconutRate = c.integer('$key.coconutsPerHour', fallback: coconuts);
    final h = c.integer('$key.hours', fallback: hours);
    return Island(
      id: id,
      name: _text(c, '$key.name', fallback: defaultName),
      fishPerHour: fishRate < 1 ? 1 : fishRate,
      coconutsPerHour: coconutRate < 1 ? 1 : coconutRate,
      hours: h < 1 ? 1 : h,
    );
  }

  /// Reads a piece of text (like an island name) from the config.
  /// GameConfig only has number readers, so we look in its params map.
  static String _text(GameConfig c, String key, {required String fallback}) {
    Object? current = c.params;
    for (final part in key.split('.')) {
      if (current is Map && current.containsKey(part)) {
        current = current[part];
      } else {
        return fallback;
      }
    }
    return current is String && current.trim().isNotEmpty ? current : fallback;
  }

  /// Island A: better at BOTH goods (absolute advantage), but relatively
  /// best at fishing.
  final Island a;

  /// Island B: worse at both, but relatively best at coconuts
  /// (comparative advantage in coconuts).
  final Island b;

  /// How many trades you may propose. If a trade doesn't make both islands
  /// better off and you have tries left, you can try again.
  final int maxTradeTries;

  /// Show extra hints (which way to specialise, the fair price range).
  final bool showHints;

  /// The cheapest opportunity cost of a fish (on the island best at fishing).
  double get lowTerms {
    final x = a.opportunityCostOfFish, y = b.opportunityCostOfFish;
    return x < y ? x : y;
  }

  /// The highest opportunity cost of a fish (on the island worst at fishing).
  double get highTerms {
    final x = a.opportunityCostOfFish, y = b.opportunityCostOfFish;
    return x > y ? x : y;
  }

  /// **Mutually beneficial terms of trade**: a price (coconuts per fish)
  /// strictly between the two islands' opportunity costs — here 0.5 to 2.
  ///
  /// Why: the fish-seller only gains if it gets MORE coconuts per fish than
  /// fishing costs it (0.5), and the fish-buyer only gains if it pays FEWER
  /// coconuts than making a fish itself would cost (2).
  bool isFairPrice(double coconutsPerFish) => coconutsPerFish > lowTerms && coconutsPerFish < highTerms;
}
