import 'dart:math' as math;

/// Where every game gets its "luck" from.
///
/// Games never call `Random()` themselves. They receive a [RandomSource], so a
/// test (or a replay) can hand them a predictable one. Same seed → same game.
abstract class RandomSource {
  /// A number in the range 0.0 (inclusive) to 1.0 (exclusive).
  double nextDouble();

  /// A whole number from 0 up to (but not including) [max].
  int nextInt(int max);

  /// Returns true with probability [p]. Example: chance(0.25) is a 1-in-4 roll.
  ///
  /// It always uses up exactly one random number, even when p is 0 or 1, so
  /// changing one probability in the config doesn't reshuffle every later roll.
  bool chance(double p) => nextDouble() < p;

  /// A random decimal between [min] and [max], e.g. uniform(0.9, 1.1) for ±10% noise.
  double uniform(double min, double max) => min + (max - min) * nextDouble();
}

/// The real random generator used in the app, built from a [seed] number.
class SeededRandom extends RandomSource {
  SeededRandom(this.seed) : _random = math.Random(seed);

  /// Stored in the `sessions` table so any game can be replayed exactly.
  final int seed;
  final math.Random _random;

  @override
  double nextDouble() => _random.nextDouble();

  @override
  int nextInt(int max) => _random.nextInt(max);
}
