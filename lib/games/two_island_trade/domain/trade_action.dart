import '../../../core/engine/game_state.dart';

/// Every move a player can make in Two-Island Trade. Each move is one turn,
/// and each one only fits one phase (see `TwoIslandTradeGame.validate`).
sealed class TradeAction extends PlayerAction {
  const TradeAction();
}

/// "Island A fishes for 6 hours, island B for 0 hours" (the rest of each
/// island's hours go to coconuts).
///
/// Used in BOTH the Alone phase and the Specialise phase. It carries both
/// islands at once, so each phase is exactly one turn and the player can
/// never leave one island unplanned.
final class AllocateAction extends TradeAction {
  const AllocateAction({required this.fishHoursA, required this.fishHoursB});

  final int fishHoursA;
  final int fishHoursB;

  @override
  Map<String, dynamic> toJson() => {'type': 'allocate', 'fishHoursA': fishHoursA, 'fishHoursB': fishHoursB};
}

/// "Island A sends 11 fish; island B sends 7 coconuts back." (Trade phase.)
final class ProposeTradeAction extends TradeAction {
  const ProposeTradeAction({required this.fishFromA, required this.coconutsFromB});

  final int fishFromA;
  final int coconutsFromB;

  @override
  Map<String, dynamic> toJson() => {'type': 'trade', 'fishFromA': fishFromA, 'coconutsFromB': coconutsFromB};
}

/// "I've looked at the results — finish the game." (Review phase.)
final class FinishReviewAction extends TradeAction {
  const FinishReviewAction();

  @override
  Map<String, dynamic> toJson() => {'type': 'finish'};
}
