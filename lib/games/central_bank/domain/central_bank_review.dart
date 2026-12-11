import 'dart:math' as math;

import '../../../core/engine/play_review.dart';
import 'central_bank_game.dart';
import 'economy_model.dart';
import 'economy_params.dart';
import 'economy_state.dart';
import 'shock.dart';

String _pct(double v) => '${v.toStringAsFixed(1)}%';
String _rate(double v) => '${v.toStringAsFixed(2)}%';

/// The best interest rates found, and how the economy would have gone.
class BestRates {
  const BestRates({required this.rates, required this.end});

  /// One rate per quarter, quarter 1 first.
  final List<double> rates;

  /// The economy at the end of the game with these rates.
  final EconomyState end;

  double get score => CentralBankGame.score(end);
}

/// The "optimized answer" for Central Bank Challenge.
///
/// We replay the economy with the SAME shocks the player had, and let the
/// computer search for the 12 rates with the highest score:
///  1. try simple rules a real central bank might use ("Taylor rules":
///     rate = neutral real rate + inflation + a × (inflation − target) + b × output gap),
///     plus the player's own rates;
///  2. then improve the best of them one quarter at a time: try every allowed
///     rate for that quarter, keep it if the score goes up, and repeat until
///     nothing improves.
/// The search only moves the rate by less than 2% per quarter ([maxStep]),
/// like real central banks — the game itself warns that bigger jumps overshoot.
/// This finds a very good answer, though (unlike the other games) it can't
/// promise nothing better exists — there are too many possibilities to try them all.
class CentralBankReviewer {
  const CentralBankReviewer();

  /// Largest change in the rate from one quarter to the next in the best plan.
  static const double maxStep = 1.75;

  /// Keeps every quarter's rate within [maxStep] of the one before
  /// (the first one within [maxStep] of the starting rate).
  static List<double> smooth(EconomyParams p, double startRate, List<double> rates) {
    final out = <double>[];
    var previous = startRate;
    for (final r in rates) {
      final next = allowed(p, r.clamp(previous - maxStep, previous + maxStep).toDouble());
      out.add(next);
      previous = next;
    }
    return out;
  }

  static const _model = EconomyModel();

  /// Plays a whole game with [rates] and the given [shocks] (one per quarter, null = none).
  static EconomyState simulate(EconomyState start, List<double> rates, List<Shock?> shocks) {
    final p = start.params;
    var s = start;
    for (var q = 0; q < p.quarters; q++) {
      s = _model.step(s, rates[q], shock: q < shocks.length ? shocks[q] : null);
      if (CentralBankGame.isCrisis(s)) return s.copyWith(status: EconomyStatus.crisis);
    }
    return s.copyWith(status: EconomyStatus.finished);
  }

  /// Rounds a rate to the nearest allowed value (0–15 in steps of 0.25).
  static double allowed(EconomyParams p, double rate) {
    final steps = ((rate - p.minRate) / p.rateStep).round();
    return (p.minRate + steps * p.rateStep).clamp(p.minRate, p.maxRate).toDouble();
  }

  /// The shocks the player had, matched back from their ids.
  static List<Shock?> shocksOf(EconomyState end) {
    Shock? find(String? id) {
      if (id == null) return null;
      for (final s in end.params.shocks) {
        if (s.id == id) return s;
      }
      return null;
    }

    // Quarters after a crisis never happened, so we assume no shocks there.
    return [for (var q = 0; q < end.params.quarters; q++) q < end.log.length ? find(end.log[q].shockId) : null];
  }

  /// Searches for the best rates (see the class comment).
  static BestRates bestRates(EconomyState start, List<Shock?> shocks, {List<double>? playerRates}) {
    final p = start.params;
    final n = p.quarters;
    double scoreOf(List<double> rates) => CentralBankGame.score(simulate(start, rates, shocks));

    // 1. Starting candidates: Taylor rules, worked out quarter by quarter as the economy moves.
    final candidates = <List<double>>[];
    for (var a = 0.0; a <= 2.0; a += 0.25) {
      for (var b = 0.0; b <= 1.5; b += 0.25) {
        final rates = <double>[];
        var s = start;
        for (var q = 0; q < n; q++) {
          // Taylor rule: neutral real rate + expected inflation + extra for being
          // above target (a) and for an overheating economy (b).
          final expected = CentralBankGame.expectedNextInflation(s);
          final wanted = p.neutralRealRate + expected + a * (expected - p.targetInflation) + b * s.outputGap;
          final previous = q == 0 ? start.policyRate : rates[q - 1];
          final rate = allowed(p, wanted.clamp(previous - maxStep, previous + maxStep).toDouble());
          rates.add(rate);
          s = _model.step(s, rate, shock: shocks[q]);
        }
        candidates.add(rates);
      }
    }
    if (playerRates != null && playerRates.isNotEmpty) {
      // Quarters the player never reached keep their last rate.
      candidates.add(
        smooth(p, start.policyRate, [for (var q = 0; q < n; q++) playerRates[math.min(q, playerRates.length - 1)]]),
      );
    }

    var best = candidates.first;
    var bestScore = scoreOf(best);
    for (final c in candidates.skip(1)) {
      final score = scoreOf(c);
      if (score > bestScore) {
        best = c;
        bestScore = score;
      }
    }

    // 2. Improve one quarter at a time until no single change helps.
    final options = [for (var r = p.minRate; r <= p.maxRate + 1e-9; r += p.rateStep) allowed(p, r)];
    for (var pass = 0; pass < 10; pass++) {
      var improved = false;
      for (var q = 0; q < n; q++) {
        final previous = q == 0 ? start.policyRate : best[q - 1];
        for (final r in options) {
          if (r == best[q]) continue;
          // Stay within maxStep of the quarter before and the quarter after.
          if ((r - previous).abs() > maxStep + 1e-9) continue;
          if (q + 1 < n && (best[q + 1] - r).abs() > maxStep + 1e-9) continue;
          final tryRates = [...best]..[q] = r;
          final score = scoreOf(tryRates);
          if (score > bestScore + 1e-9) {
            best = tryRates;
            bestScore = score;
            improved = true;
          }
        }
      }
      if (!improved) break;
    }
    return BestRates(rates: best, end: simulate(start, best, shocks));
  }

  PlayReview review(List<EconomyState> history) {
    final start = history.first;
    final end = history.last;
    final p = end.params;
    final shocks = shocksOf(end);
    final yourRates = [for (final q in end.log) q.rateSet];
    final best = bestRates(start, shocks, playerRates: yourRates);
    final yourScore = CentralBankGame.score(end);

    final steps = <ReviewStep>[
      for (var q = 0; q < p.quarters; q++)
        ReviewStep(
          label: 'Quarter ${q + 1}',
          yourMove: q < end.log.length
              ? 'Rate ${_rate(end.log[q].rateSet)} → inflation ${_pct(end.log[q].inflation)}, '
                    'jobless ${_pct(end.log[q].unemployment)}'
              : 'Game over (crisis)',
          bestMove: q < best.end.log.length
              ? 'Rate ${_rate(best.rates[q])} → inflation ${_pct(best.end.log[q].inflation)}, '
                    'jobless ${_pct(best.end.log[q].unemployment)}'
              : '—',
          note: shocks[q] == null ? null : 'Shock: ${shocks[q]!.title}.',
          matchedBest: q < end.log.length && (end.log[q].rateSet - best.rates[q]).abs() < 0.26,
        ),
    ];

    // What went wrong, for the tips.
    var bigMoves = 0;
    var crossings = 0;
    for (var q = 0; q < end.log.length; q++) {
      if ((end.log[q].rateSet - end.log[q].rateUsed).abs() >= 2) bigMoves++;
      if (q > 0) {
        final before = end.log[q - 1].inflation - p.targetInflation;
        final now = end.log[q].inflation - p.targetInflation;
        if (before.sign != now.sign && before.abs() > 0.5 && now.abs() > 0.5) crossings++;
      }
    }
    final firstQuarterGap = yourRates.isEmpty ? 0.0 : best.rates.first - yourRates.first;

    final tips = <String>[
      if (end.status == EconomyStatus.crisis)
        end.inflation > p.crisisInflation
            ? 'Inflation ran away to ${_pct(end.inflation)}. When inflation is high, raise the rate early: '
                  'it takes a quarter before it starts working.'
            : 'Unemployment shot up to ${_pct(end.unemployment)}. A rate far above inflation slows the economy '
                  'too much — ease off before jobs are lost.',
      if (firstQuarterGap >= 1)
        'At the start inflation was ${_pct(start.inflation)}, above the ${_pct(p.targetInflation)} target. '
            'The best plan raised the rate to ${_rate(best.rates.first)} straight away; you chose '
            '${_rate(yourRates.first)}. Acting early beats acting hard later.',
      if (bigMoves > 0)
        'You moved the rate by 2% or more in one go $bigMoves time${bigMoves == 1 ? '' : 's'}. Because of the '
            'delay, big moves overshoot. Small, steady steps steer better.',
      if (crossings >= 2)
        'Inflation swung from above target to below and back $crossings times. That is overshooting: '
            'start easing off BEFORE inflation reaches the target.',
      'Watch the real rate (rate − inflation). Above ${_pct(p.neutralRealRate)} cools the economy; below '
          'it heats it up.',
    ];

    return PlayReview(
      gameId: CentralBankGame.id,
      yourScore: yourScore,
      bestScore: math.max(best.score, yourScore),
      howBestWasFound:
          'We replayed the economy with the same shocks you had, and the computer searched for the 12 rates '
          'with the highest score — moving the rate by less than 2% a quarter, like a real central bank: '
          'first simple central-bank rules, then improving one quarter at a time.',
      bestPlan:
          'Score ${best.score.toStringAsFixed(1)}. Rates by quarter: '
          '${best.rates.map((r) => r.toStringAsFixed(2)).join(', ')}.',
      steps: steps,
      tips: tips,
      // The lesson matches the player's biggest mistake, checked in order of
      // how much it cost them.
      lesson: end.status == EconomyStatus.crisis && end.inflation > p.crisisInflation
          ? 'Inflation feeds on itself: when people expect prices to keep rising, they ask for higher '
                'wages and prices rise again. Raising the rate early breaks that cycle before it runs away.'
          : end.status == EconomyStatus.crisis
          ? 'Too-tight money: a rate far above inflation makes borrowing expensive, so firms invest and '
                'hire less and unemployment rises. Cooling inflation always costs some jobs — do it gently.'
          : bigMoves > 0 || crossings >= 2
          ? 'Policy lags: a rate change takes time to work, so a big move keeps pushing after the problem '
                'is fixed and overshoots. Small, early steps steer better than big, late ones.'
          : firstQuarterGap >= 1
          ? 'Acting early: inflation that is left alone becomes expected and harder to bring down. A small '
                'early rise does the work of a big late one.'
          : 'Interest rates work like a thermostat with a delay: raise the rate to cool inflation, lower it to '
                'support jobs — and because the effect comes later, steer early and gently.',
    );
  }
}
