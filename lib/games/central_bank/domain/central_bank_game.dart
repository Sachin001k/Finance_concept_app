import 'dart:math' as math;

import '../../../core/engine/chart_series.dart';
import '../../../core/engine/econ_game.dart';
import '../../../core/engine/game_config.dart';
import '../../../core/engine/game_info.dart';
import '../../../core/engine/game_outcome.dart';
import '../../../core/engine/insight.dart';
import '../../../core/engine/play_review.dart';
import '../../../core/engine/turn_result.dart';
import '../../../core/engine/validation_result.dart';
import '../../../core/random/random_source.dart';
import 'central_bank_action.dart';
import 'economy_model.dart';
import 'economy_params.dart';
import 'economy_state.dart';
import 'shock.dart';
import 'central_bank_review.dart';

/// Game 5 — Central Bank Challenge: you run the central bank for 12 quarters
/// (3 years) and set the interest rate to keep inflation near 4%.
///
/// Teaches how **interest rates control inflation**, and the engineering idea
/// of **feedback control with a delay**: like a thermostat in a slow room,
/// reacting too strongly makes things overshoot and swing back and forth.
class CentralBankGame extends EconGame<EconomyState, CentralBankAction> {
  const CentralBankGame();

  static const String id = 'central_bank';

  static const _model = EconomyModel();

  @override
  GameInfo get info => const GameInfo(
    id: id,
    title: 'Central Bank Challenge',
    pitch: 'You run the central bank. Can you tame inflation without wrecking jobs?',
    econConcept: 'Inflation & interest rates',
    mathConcept: 'Equations that feed into each other',
    engConcept: 'Feedback control with a delay',
    difficulty: 4,
    iconName: 'bank',
  );

  @override
  EconomyState initialState(GameConfig config, RandomSource rng) {
    final p = EconomyParams.fromConfig(config);
    return EconomyState(
      params: p,
      quarter: 0,
      inflation: p.startInflation,
      outputGap: p.startOutputGap,
      unemployment: p.startUnemployment,
      // Growth = normal growth + output gap (same rule as every later quarter).
      growth: p.potentialGrowth + p.startOutputGap,
      policyRate: p.startRate,
      prevRate: p.startRate,
    );
  }

  /// True if [rate] is between the limits and a whole number of steps
  /// (0.25) away from the minimum, e.g. 6.25 yes, 6.3 no.
  static bool isAllowedRate(EconomyParams p, double rate) {
    if (rate.isNaN || rate < p.minRate || rate > p.maxRate) return false;
    final steps = (rate - p.minRate) / p.rateStep;
    // A tiny tolerance, because decimals like 0.1 aren't stored exactly by computers.
    return (steps - steps.round()).abs() < 1e-9;
  }

  @override
  ValidationResult validate(EconomyState state, CentralBankAction action) {
    switch (action) {
      case SetRateAction(:final rate):
        final p = state.params;
        if (rate.isNaN || rate < p.minRate || rate > p.maxRate) {
          return ValidationResult.invalid('The rate must be between ${_num(p.minRate)}% and ${_num(p.maxRate)}%.');
        }
        if (!isAllowedRate(p, rate)) {
          return ValidationResult.invalid('Change the rate in steps of ${_num(p.rateStep)}%.');
        }
        return const ValidationResult.ok();
    }
  }

  /// Draws this quarter's shock (or none). Always uses one roll for "is there
  /// a shock?", then one more to pick which, so replays stay the same.
  static Shock? drawShock(EconomyParams p, RandomSource rng) {
    final hit = rng.chance(p.shockProbability);
    if (!hit || p.shocks.isEmpty) return null;
    return p.shocks[rng.nextInt(p.shocks.length)];
  }

  /// Inflation expected next quarter if no shock hits: π + κ·y
  /// (the Phillips curve step of the model, used by the screen as a preview).
  static double expectedNextInflation(EconomyState s) => s.inflation + s.params.phillipsSlope * s.outputGap;

  /// The real rate the player's chosen [rate] will create next quarter:
  /// r = rate − expected inflation. Above r* (1.5) cools the economy, below heats it.
  static double previewRealRate(EconomyState s, double rate) => rate - expectedNextInflation(s);

  /// Crisis: prices running away (π above 12) or mass unemployment (u above 10).
  static bool isCrisis(EconomyState s) =>
      s.inflation > s.params.crisisInflation || s.unemployment > s.params.crisisUnemployment;

  /// Close to crisis, so the screen should warn the player.
  static bool nearCrisis(EconomyState s) =>
      s.inflation >= s.params.warnInflation || s.unemployment >= s.params.warnUnemployment;

  /// The highest unemployment seen in any quarter played (start value included).
  static double peakUnemployment(EconomyState s) =>
      s.log.fold(s.params.startUnemployment, (m, q) => math.max(m, q.unemployment));

  /// Average inflation of the last 4 quarters played (or fewer if the game is shorter).
  /// Average = add them up, divide by how many.
  static double recentAverageInflation(EconomyState s) {
    final n = math.min(s.params.winQuarters, s.log.length);
    if (n == 0) return s.inflation;
    final recent = s.log.sublist(s.log.length - n);
    return recent.fold(0.0, (sum, q) => sum + q.inflation) / n;
  }

  /// Win: all quarters played without a crisis, the last 4 quarters' average
  /// inflation inside 2–6%, and unemployment never above 9%.
  static bool isWin(EconomyState s) {
    final p = s.params;
    if (s.status != EconomyStatus.finished) return false;
    final avg = recentAverageInflation(s);
    return avg >= p.bandLow && avg <= p.bandHigh && peakUnemployment(s) <= p.maxUnemployment;
  }

  @override
  TurnResult<EconomyState> applyTurn(EconomyState state, CentralBankAction action, RandomSource rng) {
    final rate = switch (action) {
      SetRateAction(:final rate) => rate,
    };
    final p = state.params;

    // (1) luck: did a shock hit this quarter? (2) the economy moves one quarter.
    final shock = drawShock(p, rng);
    var s = _model.step(state, rate, shock: shock);

    // (3) crisis ends the game at once; (4) otherwise it ends after the last quarter.
    final status = isCrisis(s)
        ? EconomyStatus.crisis
        : (s.quarter >= p.quarters ? EconomyStatus.finished : EconomyStatus.playing);
    s = s.copyWith(status: status);

    return TurnResult(
      state: s,
      events: [if (shock != null) shock.toEvent(p.shockProbability)],
      insights: _insights(state, s),
    );
  }

  List<Insight> _insights(EconomyState before, EconomyState s) {
    final p = s.params;
    final q = s.log.last;
    final out = <Insight>[];

    // What the economy felt this quarter: last quarter's rate, minus inflation.
    final feel = q.realRate > p.neutralRealRate + 0.25
        ? 'above the neutral ${_num(p.neutralRealRate)}%, so it slowed the economy down'
        : q.realRate < p.neutralRealRate - 0.25
        ? 'below the neutral ${_num(p.neutralRealRate)}%, so it sped the economy up'
        : 'close to the neutral ${_num(p.neutralRealRate)}%, so it barely pushed the economy';
    out.add(
      Insight(
        title: 'Thermostat with a delay',
        body:
            'This quarter the economy felt last quarter\'s rate of ${_rate(q.rateUsed)}. '
            'Real rate = ${_rate(q.rateUsed)} − ${_pct(before.inflation)} inflation = ${_pct(q.realRate)}, '
            '$feel. Your new rate of ${_rate(q.rateSet)} starts working next quarter.',
        kind: InsightKind.concept,
      ),
    );

    // A big jump in the rate is like yanking the thermostat knob.
    final change = (q.rateSet - q.rateUsed).abs();
    if (change >= 2) {
      out.add(
        Insight(
          title: 'Big move!',
          body:
              'You moved the rate by ${_rate(change)} in one go. Because of the delay, '
              'big moves often overshoot — small steps are easier to steer.',
          kind: InsightKind.warning,
        ),
      );
    }

    if (s.status == EconomyStatus.crisis) {
      out.add(
        Insight(
          title: 'Crisis!',
          body: s.inflation > p.crisisInflation
              ? 'Inflation hit ${_pct(s.inflation)}, above the ${_num(p.crisisInflation)}% crisis line.'
              : 'Unemployment hit ${_pct(s.unemployment)}, above the ${_num(p.crisisUnemployment)}% crisis line.',
          kind: InsightKind.warning,
        ),
      );
    } else if (nearCrisis(s)) {
      out.add(
        Insight(
          title: 'Danger zone',
          body:
              'Inflation is ${_pct(s.inflation)} and unemployment ${_pct(s.unemployment)}. '
              'Crisis starts above ${_num(p.crisisInflation)}% inflation or '
              '${_num(p.crisisUnemployment)}% unemployment.',
          kind: InsightKind.warning,
        ),
      );
    } else if (s.inflation >= p.bandLow && s.inflation <= p.bandHigh) {
      out.add(
        Insight(
          title: 'Inside the target band',
          body: 'Inflation is ${_pct(s.inflation)}, inside the ${_num(p.bandLow)}–${_num(p.bandHigh)}% band. Nice!',
          kind: InsightKind.good,
        ),
      );
    }

    if (s.unemployment > p.maxUnemployment && s.status != EconomyStatus.crisis) {
      out.add(
        Insight(
          title: 'Too many people out of work',
          body:
              'Unemployment went above ${_num(p.maxUnemployment)}%, so this game can no longer be won. '
              'Keep going and aim for the best score!',
          kind: InsightKind.warning,
        ),
      );
    }
    return out;
  }

  /// Score = max(0, 100 − wπ·Σ|π − π*| − wu·Σ max(0, u − 7)), summed over the
  /// quarters played.
  ///
  /// • |π − π*| is how far inflation was from the 4% target each quarter —
  ///   being off target in either direction costs points.
  /// • max(0, u − 7) only counts unemployment ABOVE 7% — high joblessness hurts people.
  /// A crisis scores 0 (otherwise crashing early would mean fewer quarters to lose points in).
  static double score(EconomyState s) {
    final p = s.params;
    if (s.status == EconomyStatus.crisis) return 0;
    final inflationMiss = s.log.fold(0.0, (sum, q) => sum + (q.inflation - p.targetInflation).abs());
    final joblessMiss = s.log.fold(0.0, (sum, q) => sum + math.max(0.0, q.unemployment - p.unemploymentPenaltyFrom));
    final raw = p.scoreStart - p.inflationWeight * inflationMiss - p.unemploymentWeight * joblessMiss;
    return math.max(0.0, raw);
  }

  @override
  GameOutcome evaluate(EconomyState state) {
    final p = state.params;
    final won = isWin(state);
    final avg = recentAverageInflation(state);
    final String summary;
    if (state.status == EconomyStatus.crisis) {
      summary = state.inflation > p.crisisInflation
          ? 'Crisis in quarter ${state.quarter}: inflation shot up to ${_pct(state.inflation)}.'
          : 'Crisis in quarter ${state.quarter}: unemployment rose to ${_pct(state.unemployment)}.';
    } else if (won) {
      summary =
          'You steered the economy for ${p.quarters} quarters! Inflation in the last '
          '${p.winQuarters} quarters averaged ${_pct(avg)}.';
    } else if (peakUnemployment(state) > p.maxUnemployment) {
      summary =
          'You made it through, but unemployment reached ${_pct(peakUnemployment(state))} '
          '(the limit was ${_num(p.maxUnemployment)}%).';
    } else {
      summary =
          'You made it through, but inflation in the last ${p.winQuarters} quarters averaged '
          '${_pct(avg)} — outside the ${_num(p.bandLow)}–${_num(p.bandHigh)}% band.';
    }
    return GameOutcome(
      type: won ? OutcomeType.win : OutcomeType.lose,
      score: score(state),
      summary: summary,
      learningLine:
          'Higher interest rates cool spending and bring inflation down, but they act with a delay '
          'and can cost jobs. Like a thermostat in a slow room: react calmly, in small steps.',
    );
  }

  @override
  List<ChartSeries> charts(List<EconomyState> history) {
    final p = history.isEmpty ? const EconomyParams() : history.first.params;
    List<ChartPoint> line(double Function(EconomyState) pick) => [
      for (final s in history) ChartPoint(s.quarter.toDouble(), pick(s)),
    ];
    List<ChartPoint> flat(double y) => line((_) => y);

    return [
      ChartSeries(
        id: 'inflation',
        label: 'Inflation',
        role: SeriesRole.player,
        group: 'Inflation (%)',
        points: line((s) => s.inflation),
      ),
      ChartSeries(
        id: 'band_high',
        label: 'Top ${_num(p.bandHigh)}%',
        role: SeriesRole.target,
        group: 'Inflation (%)',
        points: flat(p.bandHigh),
      ),
      ChartSeries(
        id: 'band_low',
        label: 'Bottom ${_num(p.bandLow)}%',
        role: SeriesRole.target,
        group: 'Inflation (%)',
        points: flat(p.bandLow),
      ),
      ChartSeries(
        id: 'rate',
        label: 'Interest rate',
        role: SeriesRole.secondary,
        group: 'Interest rate (%)',
        points: line((s) => s.policyRate),
      ),
      ChartSeries(
        id: 'unemployment',
        label: 'Unemployment',
        group: 'Unemployment (%)',
        points: line((s) => s.unemployment),
      ),
      ChartSeries(
        id: 'unemployment_limit',
        label: 'Limit ${_num(p.maxUnemployment)}%',
        role: SeriesRole.target,
        group: 'Unemployment (%)',
        points: flat(p.maxUnemployment),
      ),
      ChartSeries(id: 'growth', label: 'Growth', group: 'Growth (%)', points: line((s) => s.growth)),
    ];
  }

  /// The "optimized answer" shown after the game (see [CentralBankReviewer]).
  @override
  PlayReview review(List<EconomyState> history) => const CentralBankReviewer().review(history);

  @override
  Map<String, dynamic> toLog(EconomyState s) => {
    'quarter': s.quarter,
    'inflation': s.inflation,
    'outputGap': s.outputGap,
    'unemployment': s.unemployment,
    'growth': s.growth,
    'policyRate': s.policyRate,
    'prevRate': s.prevRate,
    'status': s.status.name,
    'shock': s.log.isEmpty ? null : s.log.last.shockId,
  };

  /// A percentage to one decimal place, e.g. 6.75 → "6.8%" (same as formatPercent in the app).
  static String _pct(double v) => '${v.toStringAsFixed(1)}%';

  /// An interest rate to two decimals, e.g. 6.25 → "6.25%". Rates move in
  /// 0.25 steps, so one decimal would show 6.25 as a confusing "6.3%".
  static String _rate(double v) => '${v.toStringAsFixed(2)}%';

  /// A plain number without a needless ".0", e.g. 12.0 → "12", 0.25 → "0.25".
  static String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';
}
