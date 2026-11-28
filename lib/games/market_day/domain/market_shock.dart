import 'market_curves.dart';

/// A piece of news that moves the demand or supply line for the rest of the
/// game, e.g. "Festival in town!" (a + 30). Read from the `events` list in
/// `assets/config/market_day.json`.
class MarketShock {
  const MarketShock({
    required this.id,
    required this.title,
    required this.description,
    this.weight = 1,
    this.demandA = 0,
    this.demandB = 0,
    this.supplyC = 0,
    this.supplyD = 0,
  });

  /// Builds a shock from one JSON event, e.g.
  /// `{"id": "festival", "title": "...", "effect": {"demandA": 30}}`.
  /// Missing numbers count as 0, so a typo can never crash the game.
  factory MarketShock.fromJson(Map<String, dynamic> json) {
    final effect = json['effect'] is Map ? json['effect'] as Map : const {};
    double num0(Object? v) => v is num ? v.toDouble() : 0;
    return MarketShock(
      id: json['id']?.toString() ?? 'shock',
      title: json['title']?.toString() ?? 'Market news',
      description: json['description']?.toString() ?? '',
      weight: json['weight'] is num ? (json['weight'] as num).toDouble() : 1,
      demandA: num0(effect['demandA']),
      demandB: num0(effect['demandB']),
      supplyC: num0(effect['supplyC']),
      supplyD: num0(effect['supplyD']),
    );
  }

  final String id;
  final String title;
  final String description;

  /// How likely this shock is compared with the others, once the game has
  /// decided a shock happens this round (2 = twice as likely as 1).
  final double weight;

  /// How much the shock adds to each market number (negative = takes away).
  final double demandA;
  final double demandB;
  final double supplyC;
  final double supplyD;

  /// True if the shock moves the demand line (buyers), false if only supply.
  bool get movesDemand => demandA != 0 || demandB != 0;

  /// The market after this shock: the line(s) move and stay moved.
  MarketCurves applyTo(MarketCurves m) =>
      m.shifted(demandA: demandA, demandB: demandB, supplyC: supplyC, supplyD: supplyD);

  /// The four shocks from DESIGN.md §7.2, used if the JSON has no events.
  static const List<MarketShock> defaults = [
    MarketShock(
      id: 'festival',
      title: 'Festival in town!',
      description: 'Crowds arrive for the festival: buyers want 30 more kilos at every price.',
      demandA: 30,
    ),
    MarketShock(
      id: 'bad_harvest',
      title: 'Bad harvest',
      description: 'Heavy rain spoiled the crop: sellers bring 15 fewer kilos at every price.',
      supplyC: -15,
    ),
    MarketShock(
      id: 'new_sellers',
      title: 'New sellers arrive',
      description: 'Farmers from the next village set up stalls: 15 more kilos at every price.',
      supplyC: 15,
    ),
    MarketShock(
      id: 'cheap_rumour',
      title: 'Rumour of cheaper fruit',
      description: 'People heard fruit is cheaper elsewhere: buyers want 20 fewer kilos at every price.',
      demandA: -20,
    ),
  ];
}
