import '../../../core/engine/game_state.dart';

/// Every move a player can make in Startup Stall. (There is only one kind,
/// but `sealed` keeps the same pattern as games with several kinds of move.)
sealed class StallAction extends PlayerAction {
  const StallAction();
}

/// "Today I'll sell lemonade at ₹35 a cup and make 28 cups."
final class DailyPlanAction extends StallAction {
  const DailyPlanAction({required this.price, required this.quantity});

  /// Price per cup (₹).
  final double price;

  /// Cups to make (ingredients are bought before the day starts).
  final int quantity;

  @override
  Map<String, dynamic> toJson() => {'price': price, 'quantity': quantity};
}
