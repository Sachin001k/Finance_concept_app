import '../../../core/engine/game_config.dart';
import 'shock.dart';

/// All the numbers that describe the pretend economy and the rules of the
/// game (DESIGN.md §7.5).
///
/// They come from `assets/config/central_bank.json`. The values after
/// `fallback:` are the defaults used if the JSON is missing a number.
class EconomyParams {
  const EconomyParams({
    this.targetInflation = 4.0,
    this.neutralRealRate = 1.5,
    this.persistence = 0.75,
    this.rateSensitivity = 0.4,
    this.phillipsSlope = 0.25,
    this.okun = 0.5,
    this.naturalUnemployment = 6.0,
    this.potentialGrowth = 6.0,
    this.outputGapLimit = 6.0,
    this.startInflation = 6.5,
    this.startOutputGap = 1.0,
    this.startRate = 6.0,
    this.startUnemployment = 5.5,
    this.quarters = 12,
    this.minRate = 0,
    this.maxRate = 15,
    this.rateStep = 0.25,
    this.crisisInflation = 12,
    this.crisisUnemployment = 10,
    this.bandLow = 2,
    this.bandHigh = 6,
    this.winQuarters = 4,
    this.maxUnemployment = 9,
    this.warnInflation = 10,
    this.warnUnemployment = 8,
    this.scoreStart = 100,
    this.inflationWeight = 1.25,
    this.unemploymentWeight = 3.0,
    this.unemploymentPenaltyFrom = 7,
    this.shockProbability = 0.3,
    this.shocks = Shock.defaults,
  });

  factory EconomyParams.fromConfig(GameConfig c) {
    final shocks = [for (final e in c.events) Shock.fromJson(e)];
    return EconomyParams(
      targetInflation: c.number('targetInflation', fallback: 4.0),
      neutralRealRate: c.number('neutralRealRate', fallback: 1.5),
      persistence: c.number('persistence', fallback: 0.75),
      rateSensitivity: c.number('rateSensitivity', fallback: 0.4),
      phillipsSlope: c.number('phillipsSlope', fallback: 0.25),
      okun: c.number('okun', fallback: 0.5),
      naturalUnemployment: c.number('naturalUnemployment', fallback: 6.0),
      potentialGrowth: c.number('potentialGrowth', fallback: 6.0),
      outputGapLimit: c.number('outputGapLimit', fallback: 6.0),
      startInflation: c.number('start.inflation', fallback: 6.5),
      startOutputGap: c.number('start.outputGap', fallback: 1.0),
      startRate: c.number('start.rate', fallback: 6.0),
      startUnemployment: c.number('start.unemployment', fallback: 5.5),
      quarters: c.integer('quarters', fallback: 12),
      minRate: c.number('rate.min', fallback: 0),
      maxRate: c.number('rate.max', fallback: 15),
      rateStep: c.number('rate.step', fallback: 0.25),
      crisisInflation: c.number('crisis.inflation', fallback: 12),
      crisisUnemployment: c.number('crisis.unemployment', fallback: 10),
      bandLow: c.number('win.bandLow', fallback: 2),
      bandHigh: c.number('win.bandHigh', fallback: 6),
      winQuarters: c.integer('win.lastQuarters', fallback: 4),
      maxUnemployment: c.number('win.maxUnemployment', fallback: 9),
      warnInflation: c.number('warn.inflation', fallback: 10),
      warnUnemployment: c.number('warn.unemployment', fallback: 8),
      scoreStart: c.number('score.start', fallback: 100),
      inflationWeight: c.number('score.inflationWeight', fallback: 1.25),
      unemploymentWeight: c.number('score.unemploymentWeight', fallback: 3.0),
      unemploymentPenaltyFrom: c.number('score.unemploymentPenaltyFrom', fallback: 7),
      shockProbability: c.number('shockProbability', fallback: 0.3),
      shocks: shocks.isEmpty ? Shock.defaults : shocks,
    );
  }

  /// π* — the inflation the central bank aims for (4% for India's RBI).
  final double targetInflation;

  /// r* — the "neutral" real interest rate: neither speeds up nor slows down the economy.
  final double neutralRealRate;

  /// ρ — how much of this quarter's boom or slump carries on into the next (0–1).
  final double persistence;

  /// σ — how strongly a high real rate slows the economy down.
  final double rateSensitivity;

  /// κ — Phillips curve slope: how much a boom pushes inflation up.
  final double phillipsSlope;

  /// θ — Okun's law: how much a boom lowers unemployment.
  final double okun;

  /// u* — unemployment when the economy is running exactly at its normal speed.
  final double naturalUnemployment;

  /// Growth when the economy is running at its normal speed (output gap 0).
  final double potentialGrowth;

  /// The output gap is kept between −limit and +limit so numbers stay sensible.
  final double outputGapLimit;

  final double startInflation;
  final double startOutputGap;
  final double startRate;
  final double startUnemployment;

  /// How many quarters (3-month turns) the game lasts.
  final int quarters;

  /// Allowed policy rates: from [minRate] to [maxRate] in steps of [rateStep].
  final double minRate;
  final double maxRate;
  final double rateStep;

  /// Crisis: inflation above this OR unemployment above that ends the game at once.
  final double crisisInflation;
  final double crisisUnemployment;

  /// The inflation target band (2–6%).
  final double bandLow;
  final double bandHigh;

  /// Win: the average inflation of this many final quarters must be in the band…
  final int winQuarters;

  /// …and unemployment must never go above this.
  final double maxUnemployment;

  /// The screen warns "close to crisis" from these levels.
  final double warnInflation;
  final double warnUnemployment;

  /// Score = start − inflationWeight·Σ|π − π*| − unemploymentWeight·Σ max(0, u − penaltyFrom).
  ///
  /// Why inflationWeight is 1.25 and not DESIGN's 2: inflation starts at 6.5
  /// and, because of the delay, nobody can fix the first few quarters, so even
  /// a good player misses the 4% target by about 20–27 points in total over 12
  /// quarters. With weight 2 a sensible player scored only ~45 and a so-so one
  /// ~25. With 1.25 (simulated over 500 seeds): a simple "Taylor rule" player
  /// scores ~67, a careful one ~70–75, a weak one ~50, and holding the rate
  /// still ends in a crisis (0). The unemployment weight stays at DESIGN's 3.
  final double scoreStart;
  final double inflationWeight;
  final double unemploymentWeight;
  final double unemploymentPenaltyFrom;

  /// Chance each quarter that one of the [shocks] hits.
  final double shockProbability;
  final List<Shock> shocks;
}
