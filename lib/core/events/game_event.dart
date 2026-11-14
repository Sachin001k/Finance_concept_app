/// Something that can happen to the player by luck: a storm, a festival, an oil shock.
class GameEvent {
  const GameEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.probability,
  });

  final String id;
  final String title;
  final String description;

  /// Chance it happens in a turn: 0.25 means a 1-in-4 chance.
  final double probability;

  Map<String, dynamic> toJson() => {'id': id, 'title': title};
}
