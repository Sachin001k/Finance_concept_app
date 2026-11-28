/// A basket of the two goods on the islands: some fish and some coconuts.
///
/// Used for what an island *produces* and for what it ends up *eating*
/// (its consumption) after trading.
class Bundle {
  const Bundle({required this.fish, required this.coconuts});

  /// An empty basket.
  static const Bundle zero = Bundle(fish: 0, coconuts: 0);

  final int fish;
  final int coconuts;

  /// True if this basket is *better* than [other] with no downside:
  /// at least as many fish AND at least as many coconuts, and strictly more
  /// of at least one of them.
  ///
  /// Economics idea: if you get more of something without giving up anything,
  /// you are clearly better off. That is how we decide if trade helped.
  bool dominates(Bundle other) =>
      fish >= other.fish && coconuts >= other.coconuts && (fish > other.fish || coconuts > other.coconuts);

  /// The change from [other] to this basket, e.g. "+1 fish, +1 coconut".
  /// Negative numbers mean this basket has less.
  Bundle minus(Bundle other) => Bundle(fish: fish - other.fish, coconuts: coconuts - other.coconuts);

  /// Fish plus coconuts, counting each item as 1 point (used for the score).
  int get total => fish + coconuts;

  Map<String, dynamic> toJson() => {'fish': fish, 'coconuts': coconuts};

  @override
  bool operator ==(Object other) => other is Bundle && other.fish == fish && other.coconuts == coconuts;

  @override
  int get hashCode => Object.hash(fish, coconuts);

  @override
  String toString() => '$fish fish, $coconuts coconuts';
}
