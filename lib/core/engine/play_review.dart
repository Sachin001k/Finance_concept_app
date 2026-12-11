/// One turn of the "optimized answer": what the player did next to what the
/// best play would have done in the same situation.
class ReviewStep {
  const ReviewStep({
    required this.label,
    required this.yourMove,
    required this.bestMove,
    this.note,
    this.matchedBest = false,
  });

  /// e.g. "Day 3", "Round 5", "Quarter 2".
  final String label;

  /// The player's choice in words, e.g. "Fish 3h · Water 2h · Wood 5h".
  final String yourMove;

  /// The best choice in words.
  final String bestMove;

  /// Why it mattered, e.g. "Storm at night: −3 food and −3 water without a shelter."
  final String? note;

  /// True when the player's move was as good as the best one.
  final bool matchedBest;

  Map<String, dynamic> toJson() => {
    'label': label,
    'you': yourMove,
    'best': bestMove,
    'note': note,
    'matched': matchedBest,
  };

  factory ReviewStep.fromJson(Map<String, dynamic> j) => ReviewStep(
    label: j['label']?.toString() ?? '',
    yourMove: j['you']?.toString() ?? '',
    bestMove: j['best']?.toString() ?? '',
    note: j['note']?.toString(),
    matchedBest: j['matched'] == true,
  );
}

/// How a game's score is measured: in points, or in rupees of profit.
enum ScoreUnit { points, rupees }

/// The "optimized answer" for one finished game (shown after the game ends).
///
/// It is worked out by replaying the game with the SAME luck the player had
/// (same weather, shocks or news) and finding the best possible moves. So the
/// comparison is fair: the only difference is the decisions.
class PlayReview {
  const PlayReview({
    required this.gameId,
    required this.yourScore,
    required this.bestScore,
    required this.howBestWasFound,
    required this.bestPlan,
    required this.steps,
    required this.tips,
    required this.lesson,
    this.scoreUnit = ScoreUnit.points,
  });

  final String gameId;

  /// Whether the scores are points or rupees (for showing them).
  final ScoreUnit scoreUnit;

  /// The player's score, measured the same way as [bestScore].
  final double yourScore;

  /// The best score possible with the same luck.
  final double bestScore;

  /// One or two sentences: how the best answer was found (e.g. "We tried
  /// every way to split your hours, with the same weather you had").
  final String howBestWasFound;

  /// The best plan in one short paragraph.
  final String bestPlan;

  /// Turn by turn: your move vs the best move.
  final List<ReviewStep> steps;

  /// How to improve next time: concrete tips built from the player's mistakes.
  final List<String> tips;

  /// The economics idea the mistakes teach.
  final String lesson;

  /// Optimality score, 0–100: how close the player came to the best score.
  ///
  /// optimality = 100 × your score ÷ best score, kept between 0 and 100.
  /// (If the best score is 0 or less, matching it counts as 100.)
  double get optimality {
    if (bestScore <= 0) return yourScore >= bestScore ? 100 : 0;
    return (100 * yourScore / bestScore).clamp(0.0, 100.0).toDouble();
  }

  /// A short verdict for the optimality score.
  String get grade {
    final o = optimality;
    if (o >= 99.95) return 'Optimal!';
    if (o >= 85) return 'Excellent';
    if (o >= 70) return 'Good';
    if (o >= 50) return 'Getting there';
    return 'Keep practising';
  }

  Map<String, dynamic> toJson() => {
    'gameId': gameId,
    'yourScore': yourScore,
    'bestScore': bestScore,
    'how': howBestWasFound,
    'bestPlan': bestPlan,
    'steps': [for (final s in steps) s.toJson()],
    'tips': tips,
    'lesson': lesson,
    'unit': scoreUnit.name,
  };

  /// Reads a saved review back. Missing values become empty, so an old or
  /// damaged save never crashes the app.
  factory PlayReview.fromJson(Map<String, dynamic> j) {
    double number(Object? v) => v is num ? v.toDouble() : 0;
    final steps = j['steps'];
    final tips = j['tips'];
    return PlayReview(
      gameId: j['gameId']?.toString() ?? '',
      yourScore: number(j['yourScore']),
      bestScore: number(j['bestScore']),
      howBestWasFound: j['how']?.toString() ?? '',
      bestPlan: j['bestPlan']?.toString() ?? '',
      steps: steps is List
          ? [
              for (final s in steps)
                if (s is Map<String, dynamic>) ReviewStep.fromJson(s),
            ]
          : const [],
      tips: tips is List ? [for (final t in tips) t.toString()] : const [],
      lesson: j['lesson']?.toString() ?? '',
      scoreUnit: ScoreUnit.values.firstWhere((u) => u.name == j['unit'], orElse: () => ScoreUnit.points),
    );
  }
}

/// Rounds to one decimal place for sentences, e.g. 72.456 → "72.5".
String oneDecimal(double v) => v.toStringAsFixed(1);
