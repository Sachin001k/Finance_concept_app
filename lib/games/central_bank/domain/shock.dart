import '../../../core/events/game_event.dart';

/// A surprise that hits the economy for one quarter, like an oil price spike.
///
/// A shock pushes inflation and/or the output gap up or down by a fixed amount
/// (in percentage points). The central bank cannot stop it — it can only react.
class Shock {
  const Shock({
    required this.id,
    required this.title,
    required this.description,
    this.inflation = 0,
    this.outputGap = 0,
  });

  /// Reads one shock from the `events` list in `assets/config/central_bank.json`, e.g.
  /// `{"id": "oil_spike", "title": "...", "description": "...", "effect": {"inflation": 1.0}}`.
  /// Missing numbers count as 0, so a typo can't crash the game.
  factory Shock.fromJson(Map<String, dynamic> json) {
    final effect = json['effect'];
    double read(String key) {
      final v = effect is Map ? effect[key] : null;
      return v is num ? v.toDouble() : 0;
    }

    return Shock(
      id: json['id']?.toString() ?? 'shock',
      title: json['title']?.toString() ?? 'Surprise!',
      description: json['description']?.toString() ?? '',
      inflation: read('inflation'),
      outputGap: read('outputGap'),
    );
  }

  final String id;
  final String title;
  final String description;

  /// Added straight to next quarter's inflation (shockπ in DESIGN §7.5).
  final double inflation;

  /// Added straight to next quarter's output gap (shockY in DESIGN §7.5).
  final double outputGap;

  /// The four shocks from DESIGN §7.5, used if the JSON has no `events`.
  static const List<Shock> defaults = [
    Shock(
      id: 'oil_spike',
      title: 'Oil price spike',
      description: 'Fuel got expensive, so transport and many other prices rose.',
      inflation: 1.0,
    ),
    Shock(id: 'good_monsoon', title: 'Good monsoon', description: 'A big harvest made food cheaper.', inflation: -0.7),
    Shock(
      id: 'global_slowdown',
      title: 'Global slowdown',
      description: 'Other countries bought fewer of our exports, so the economy slowed.',
      outputGap: -1.0,
    ),
    Shock(
      id: 'investment_boom',
      title: 'Investment boom',
      description: 'Companies built lots of new factories, so the economy sped up.',
      outputGap: 0.8,
    ),
  ];

  /// The same shock as a [GameEvent], so the turn-result sheet can show it.
  GameEvent toEvent(double probability) =>
      GameEvent(id: id, title: title, description: description, probability: probability);
}
