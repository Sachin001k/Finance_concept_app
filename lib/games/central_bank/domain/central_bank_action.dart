import '../../../core/engine/game_state.dart';

/// Every move a player can make in Central Bank Challenge. (There is only one
/// kind, but `sealed` keeps the same pattern as games with several kinds of move.)
sealed class CentralBankAction extends PlayerAction {
  const CentralBankAction();
}

/// "Set the policy interest rate to 6.25%." Allowed: 0–15 in steps of 0.25.
final class SetRateAction extends CentralBankAction {
  const SetRateAction(this.rate);

  /// The new policy rate, in % per year.
  final double rate;

  @override
  Map<String, dynamic> toJson() => {'rate': rate};
}
