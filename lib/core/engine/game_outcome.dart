/// How a game session ended.
enum OutcomeType {
  win,
  lose,

  /// The player quit, or the app closed in the middle of the game.
  abandoned;

  /// Reads the value back from the database text ('win', 'lose', ...).
  static OutcomeType? fromName(String? name) {
    for (final t in values) {
      if (t.name == name) return t;
    }
    return null;
  }
}

/// The final verdict, worked out by the game when the state says it is over.
class GameOutcome {
  const GameOutcome({
    required this.type,
    required this.score,
    required this.summary,
    required this.learningLine,
  });

  final OutcomeType type;
  final double score;

  /// What happened, e.g. "You survived all 7 days!"
  final String summary;

  /// The one economics idea to take away from this game.
  final String learningLine;
}
