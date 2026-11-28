/// The steps of Two-Island Trade, always played in this order. They can't be
/// skipped: the game only accepts the action that fits the current phase.
enum TradePhase {
  /// 1. Each island lives alone and makes everything it eats ("autarky").
  autarky('Alone'),

  /// 2. Each island changes its hours, ideally towards what it is relatively best at.
  specialise('Specialise'),

  /// 3. The islands swap fish for coconuts.
  trade('Trade'),

  /// 4. Compare what each island has now with what it had alone.
  review('Review'),

  /// The game has ended (not shown as a step).
  finished('Finished');

  const TradePhase(this.label);

  /// Short name shown in the step bar.
  final String label;

  /// 1-based step number (finished counts as step 4, the last one).
  int get step => this == finished ? 4 : index + 1;
}
