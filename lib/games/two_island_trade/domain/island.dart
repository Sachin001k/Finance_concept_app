import 'bundle.dart';

/// One island: how fast its people catch fish and pick coconuts, and how many
/// hours they have to work each day.
class Island {
  const Island({
    required this.id,
    required this.name,
    required this.fishPerHour,
    required this.coconutsPerHour,
    required this.hours,
  });

  /// 'A' or 'B'.
  final String id;

  /// Name shown to the player, e.g. 'Big Island'.
  final String name;

  /// Fish caught in one hour of fishing.
  final int fishPerHour;

  /// Coconuts picked in one hour of coconut picking.
  final int coconutsPerHour;

  /// Working hours in a day. Every hour not spent fishing is spent on coconuts.
  final int hours;

  /// What the island makes if it spends [fishHours] fishing and the rest of
  /// its hours picking coconuts.
  ///
  /// Formula: production = rate × hours, for each good.
  /// Example (Big Island, 4 h fishing): 6 × 4 = 24 fish, 3 × (8 − 4) = 12 coconuts.
  Bundle produce(int fishHours) =>
      Bundle(fish: fishPerHour * fishHours, coconuts: coconutsPerHour * (hours - fishHours));

  /// Most fish possible: every hour spent fishing (one end of the frontier).
  int get maxFish => fishPerHour * hours;

  /// Most coconuts possible: every hour spent on coconuts (the other end).
  int get maxCoconuts => coconutsPerHour * hours;

  /// **Opportunity cost of 1 fish**, measured in coconuts.
  ///
  /// Catching one fish takes 1/fishPerHour hours. In that time the island
  /// could have picked coconutsPerHour × (1/fishPerHour) coconuts instead.
  /// So: cost of 1 fish = coconutsPerHour ÷ fishPerHour.
  /// Big Island: 3 ÷ 6 = 0.5 coconut. Small Island: 2 ÷ 1 = 2 coconuts.
  double get opportunityCostOfFish => coconutsPerHour / fishPerHour;

  /// **Opportunity cost of 1 coconut**, measured in fish (the flip side):
  /// fishPerHour ÷ coconutsPerHour. Big Island: 2 fish. Small Island: 0.5 fish.
  double get opportunityCostOfCoconut => fishPerHour / coconutsPerHour;
}

/// Writes a number without useless zeros: 0.5 → "0.5", 2.0 → "2", 0.6363 → "0.64".
String formatAmount(double value) {
  final fixed = value.toStringAsFixed(2);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}
