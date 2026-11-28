import 'bundle.dart';

/// A trade between the islands: Big Island (A) sends some fish to Small
/// Island (B), and B sends some coconuts back.
class TradeDeal {
  const TradeDeal({required this.fishFromA, required this.coconutsFromB});

  /// Fish that island A gives to island B.
  final int fishFromA;

  /// Coconuts that island B gives to island A.
  final int coconutsFromB;

  /// **Terms of trade** = coconuts paid for each fish.
  ///
  /// Example: 7 coconuts for 11 fish → 7 ÷ 11 ≈ 0.64 coconut per fish.
  /// (If no fish are traded there is no price, so we return 0.)
  double get termsOfTrade => fishFromA == 0 ? 0 : coconutsFromB / fishFromA;

  /// What island A has after trading: it loses the fish it sent and gains
  /// the coconuts it received. Example: 36 − 11 = 25 fish, 6 + 7 = 13 coconuts.
  Bundle finalA(Bundle producedByA) =>
      Bundle(fish: producedByA.fish - fishFromA, coconuts: producedByA.coconuts + coconutsFromB);

  /// What island B has after trading: it gains the fish and loses the
  /// coconuts it sent. Example: 0 + 11 = 11 fish, 16 − 7 = 9 coconuts.
  Bundle finalB(Bundle producedByB) =>
      Bundle(fish: producedByB.fish + fishFromA, coconuts: producedByB.coconuts - coconutsFromB);

  Map<String, dynamic> toJson() => {'fishFromA': fishFromA, 'coconutsFromB': coconutsFromB};
}
