import 'economy_state.dart';
import 'shock.dart';

/// The maths of the pretend economy: one call to [step] moves it forward one
/// quarter (DESIGN.md §7.5). It is a tiny version of the model real central
/// banks use.
///
/// Key idea — the **policy delay**: the rate the player sets this quarter only
/// affects the economy NEXT quarter. Like a thermostat in a slow room: turn
/// the knob now, and the room warms up later.
class EconomyModel {
  const EconomyModel();

  /// Plays one quarter. [newRate] is the player's decision (it acts next
  /// quarter); [shock] is the surprise drawn for this quarter, if any.
  ///
  /// Returns the economy at the end of the quarter, with the quarter counter
  /// moved on and a [QuarterLog] added. It does NOT decide win/lose — the game does.
  EconomyState step(EconomyState s, double newRate, {Shock? shock}) {
    final p = s.params;
    final shockY = shock?.outputGap ?? 0;
    final shockPi = shock?.inflation ?? 0;

    // Real rate: r = i(t−1) − π(t).
    // The rate set LAST quarter (s.policyRate), minus inflation now. If prices
    // rise 6% a year and a loan costs 6%, borrowing really costs about 0%.
    final r = s.policyRate - s.inflation;

    // Output gap: y(t+1) = ρ·y(t) − σ·(r − r*) + shockY, kept within ±limit.
    // A boom fades slowly (ρ·y). A real rate above neutral (r > r*) makes loans
    // dear, so people and firms spend less and the economy slows (− σ·(r − r*)).
    final rawGap = p.persistence * s.outputGap - p.rateSensitivity * (r - p.neutralRealRate) + shockY;
    final gap = rawGap.clamp(-p.outputGapLimit, p.outputGapLimit).toDouble();

    // Inflation: π(t+1) = π(t) + κ·y(t) + shockπ.
    // Phillips curve: when the economy runs hot (y > 0) shops and workers can
    // ask for more, so inflation creeps up; in a slump (y < 0) it eases off.
    final inflation = s.inflation + p.phillipsSlope * s.outputGap + shockPi;

    // Unemployment (Okun's law): u(t+1) = u* − θ·y(t+1).
    // A booming economy needs more workers, so unemployment falls below normal.
    final unemployment = p.naturalUnemployment - p.okun * gap;

    // Growth: g(t+1) = gPotential + y(t+1).
    // Normal growth plus the extra (or missing) speed from the output gap.
    final growth = p.potentialGrowth + gap;

    final entry = QuarterLog(
      quarter: s.quarter + 1,
      rateSet: newRate,
      rateUsed: s.policyRate,
      realRate: r,
      inflation: inflation,
      outputGap: gap,
      unemployment: unemployment,
      growth: growth,
      shockId: shock?.id,
    );

    return s.copyWith(
      quarter: s.quarter + 1,
      inflation: inflation,
      outputGap: gap,
      unemployment: unemployment,
      growth: growth,
      policyRate: newRate,
      prevRate: s.policyRate,
      log: [...s.log, entry],
    );
  }
}
