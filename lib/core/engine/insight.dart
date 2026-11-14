/// What kind of message an [Insight] is, so the UI can pick an icon and colour.
enum InsightKind {
  /// A neutral explanation of what happened.
  info,

  /// The player did something smart.
  good,

  /// A mistake or a risk the player should notice.
  warning,

  /// The economics idea behind what happened (the "aha" moment).
  concept,
}

/// A short explanation shown after a turn, e.g. "Shortage: buyers left empty-handed."
class Insight {
  const Insight({required this.title, required this.body, this.kind = InsightKind.info});

  final String title;
  final String body;
  final InsightKind kind;

  Map<String, dynamic> toJson() => {'title': title, 'body': body, 'kind': kind.name};
}
