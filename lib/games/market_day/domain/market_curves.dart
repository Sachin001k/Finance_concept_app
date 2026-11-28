import 'dart:math' as math;

/// The two straight lines that describe the fruit market (DESIGN.md §7.2):
///
/// * **Demand** — how many kilos buyers want at each price: Qd = a − b·P
/// * **Supply** — how many kilos sellers bring at each price: Qs = c + d·P
///
/// With the defaults a = 100, b = 2, c = 10, d = 1 the two lines cross at
/// P* = ₹30, Q* = 40 kg: the *equilibrium* (balance point) of the market.
class MarketCurves {
  const MarketCurves({required this.demandA, required this.demandB, required this.supplyC, required this.supplyD});

  /// a: how many kilos buyers would want if fruit were free.
  /// A bigger `a` means the whole demand line moves right (more buyers).
  final double demandA;

  /// b: how many fewer kilos buyers want for every ₹1 the price goes up.
  final double demandB;

  /// c: the starting amount sellers bring, before price matters.
  /// A bigger `c` means the whole supply line moves right (more sellers).
  final double supplyC;

  /// d: how many more kilos sellers bring for every ₹1 the price goes up.
  final double supplyD;

  /// Qd = a − b·P, never below 0.
  /// Economics: the higher the price, the fewer kilos buyers want (law of demand).
  double quantityDemanded(double price) => math.max(0, demandA - demandB * price);

  /// Qs = c + d·P, never below 0.
  /// Economics: the higher the price, the more kilos sellers bring, because
  /// selling becomes more worth their while (law of supply).
  double quantitySupplied(double price) => math.max(0, supplyC + supplyD * price);

  /// P* = (a − c) / (b + d).
  /// Economics: the one price where buyers want exactly as much as sellers
  /// bring. It comes from setting a − b·P = c + d·P and solving for P.
  /// (If b + d is 0 the lines never cross, so we return 0 instead of crashing.)
  double get equilibriumPrice {
    final slopes = demandB + supplyD;
    if (slopes <= 0) return 0;
    return (demandA - supplyC) / slopes;
  }

  /// Q* = a − b·P*, never below 0.
  /// Economics: how many kilos change hands when the price is at balance.
  double get equilibriumQuantity => quantityDemanded(equilibriumPrice);

  /// A copy with some numbers moved, e.g. a festival adds 30 to `a`.
  MarketCurves shifted({double demandA = 0, double demandB = 0, double supplyC = 0, double supplyD = 0}) =>
      MarketCurves(
        demandA: this.demandA + demandA,
        demandB: this.demandB + demandB,
        supplyC: this.supplyC + supplyC,
        supplyD: this.supplyD + supplyD,
      );

  Map<String, dynamic> toJson() => {'a': demandA, 'b': demandB, 'c': supplyC, 'd': supplyD};
}
