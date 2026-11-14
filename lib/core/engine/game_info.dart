/// The "box cover" of a game: name, pitch and which ideas it teaches.
class GameInfo {
  const GameInfo({
    required this.id,
    required this.title,
    required this.pitch,
    required this.econConcept,
    required this.mathConcept,
    required this.engConcept,
    required this.difficulty,
    required this.iconName,
  });

  /// Short id used in routes, config file names and the database, e.g. 'market_day'.
  final String id;
  final String title;

  /// One sentence that makes someone want to play.
  final String pitch;
  final String econConcept;
  final String mathConcept;
  final String engConcept;

  /// 1 (easiest) to 5 (hardest).
  final int difficulty;

  /// Name of the icon the UI should show (looked up in the presentation layer,
  /// because icons are a Flutter thing).
  final String iconName;
}
