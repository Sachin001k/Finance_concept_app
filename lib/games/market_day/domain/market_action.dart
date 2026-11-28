import '../../../core/engine/game_state.dart';

/// Every move a player can make in Market Day. (There is only one kind,
/// but `sealed` keeps the same pattern as games with several kinds of move.)
sealed class MarketAction extends PlayerAction {
  const MarketAction();
}

/// "Today the fruit price is ₹30 per kilo."
final class SetPriceAction extends MarketAction {
  const SetPriceAction(this.price);

  /// Price per kilo, in whole rupees.
  final int price;

  @override
  Map<String, dynamic> toJson() => {'price': price};
}
