import 'dart:convert';
import 'dart:io';

import 'package:econplay/core/engine/chart_series.dart';
import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/engine/game_outcome.dart';
import 'package:econplay/core/random/random_source.dart';
import 'package:econplay/games/central_bank/domain/central_bank_action.dart';
import 'package:econplay/games/central_bank/domain/central_bank_game.dart';
import 'package:econplay/games/central_bank/domain/economy_model.dart';
import 'package:econplay/games/central_bank/domain/economy_params.dart';
import 'package:econplay/games/central_bank/domain/economy_state.dart';
import 'package:econplay/games/central_bank/domain/shock.dart';
import 'package:flutter_test/flutter_test.dart';

/// Dice that always rolls the same number: 0.99 = no shock, 0.0 = a shock
/// (and nextInt picks shock number [pick]).
class FixedRandom extends RandomSource {
  FixedRandom(this.value, {this.pick = 0});
  final double value;
  final int pick;
  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => pick;
}

/// A simple "Taylor rule", the kind of recipe real central banks look at:
/// rate = r* + π + 0.5·(π − π*) + 0.5·y, rounded to the nearest 0.25 and kept in 0–15.
/// (Raise the rate more than inflation went up, plus a bit extra in a boom.)
double taylorRate(EconomyState s) {
  final p = s.params;
  final raw = p.neutralRealRate + s.inflation + 0.5 * (s.inflation - p.targetInflation) + 0.5 * s.outputGap;
  return ((raw * 4).round() / 4).clamp(0.0, 15.0);
}

void main() {
  const game = CentralBankGame();
  const model = EconomyModel();
  final noShock = FixedRandom(0.99);
  final start = game.initialState(const GameConfig.empty(Difficulty.normal), noShock);

  /// Plays every quarter with [rule] until the game ends.
  EconomyState playOut(EconomyState s, double Function(EconomyState) rule, RandomSource rng) {
    while (!s.isOver) {
      s = game.applyTurn(s, SetRateAction(rule(s)), rng).state;
    }
    return s;
  }

  test('starting values match DESIGN §7.5', () {
    expect(start.inflation, 6.5);
    expect(start.outputGap, 1.0);
    expect(start.policyRate, 6.0);
    expect(start.unemployment, 5.5);
    expect(start.growth, 7.0); // 6 potential + 1 output gap
    expect(start.params.quarters, 12);
    expect(start.currentQuarter, 1);
  });

  group('§7.5 first step with the rate held at 6', () {
    final s1 = model.step(start, 6);

    test('r = 6 − 6.5 = −0.5', () => expect(s1.log.single.realRate, closeTo(-0.5, 1e-9)));
    test('y = 0.75·1 − 0.4·(−0.5 − 1.5) = 1.55', () => expect(s1.outputGap, closeTo(1.55, 1e-9)));
    test('π = 6.5 + 0.25·1 = 6.75', () => expect(s1.inflation, closeTo(6.75, 1e-9)));
    test('u = 6 − 0.5·1.55 = 5.225', () => expect(s1.unemployment, closeTo(5.225, 1e-9)));
    test('g = 6 + 1.55 = 7.55', () => expect(s1.growth, closeTo(7.55, 1e-9)));

    test('applyTurn gives the same numbers and moves to quarter 2', () {
      final s = game.applyTurn(start, const SetRateAction(6), noShock).state;
      expect(s.outputGap, closeTo(1.55, 1e-9));
      expect(s.inflation, closeTo(6.75, 1e-9));
      expect(s.unemployment, closeTo(5.225, 1e-9));
      expect(s.quarter, 1);
      expect(s.currentQuarter, 2);
      expect(s.status, EconomyStatus.playing);
    });
  });

  test('policy delay: the rate set now only matters next quarter', () {
    // Quarter 1 looks the same whether the player picks 0% or 15%…
    final low = model.step(start, 0);
    final high = model.step(start, 15);
    expect(low.outputGap, high.outputGap);
    expect(low.inflation, high.inflation);
    expect(high.policyRate, 15);
    expect(high.prevRate, 6);
    // …but in quarter 2 the high rate slows the economy much more.
    final low2 = model.step(low, 6);
    final high2 = model.step(high, 6);
    expect(high2.outputGap, lessThan(low2.outputGap));
    // Real rate in quarter 2 uses the rate set in quarter 1: 15 − 6.75 = 8.25.
    expect(high2.log.last.realRate, closeTo(8.25, 1e-9));
  });

  group('output gap is clamped to [−6, 6]', () {
    test('a huge real rate cannot push it below −6', () {
      // r = 15 − 0 = 15 → y = 0 − 0.4·(15 − 1.5) = −5.4, plus −1 slowdown = −6.4 → −6.
      final s = start.copyWith(inflation: 0, outputGap: 0, policyRate: 15);
      final next = model.step(s, 15, shock: Shock.defaults[2]);
      expect(next.outputGap, -6);
      expect(next.unemployment, closeTo(6 + 0.5 * 6, 1e-9)); // Okun uses the clamped gap
    });

    test('a very negative real rate cannot push it above 6', () {
      final s = start.copyWith(inflation: 11, outputGap: 5, policyRate: 0);
      expect(model.step(s, 0).outputGap, 6);
    });
  });

  group('shocks', () {
    test('oil spike adds 1.0 to inflation', () {
      final calm = model.step(start, 6);
      final oil = game.applyTurn(start, const SetRateAction(6), FixedRandom(0.0, pick: 0));
      expect(oil.events.single.id, 'oil_spike');
      expect(oil.state.inflation, closeTo(calm.inflation + 1.0, 1e-9));
      expect(oil.state.log.last.shockId, 'oil_spike');
    });

    test('global slowdown takes 1.0 off the output gap', () {
      final calm = model.step(start, 6);
      final slow = game.applyTurn(start, const SetRateAction(6), FixedRandom(0.0, pick: 2));
      expect(slow.events.single.id, 'global_slowdown');
      expect(slow.state.outputGap, closeTo(calm.outputGap - 1.0, 1e-9));
    });

    test('no shock when the roll is above the probability', () {
      expect(game.applyTurn(start, const SetRateAction(6), noShock).events, isEmpty);
    });
  });

  group('validation', () {
    bool ok(double r) => game.validate(start, SetRateAction(r)).isValid;

    test('0 to 15 in steps of 0.25 is allowed', () {
      expect(ok(0), isTrue);
      expect(ok(6.25), isTrue);
      expect(ok(7.5), isTrue);
      expect(ok(15), isTrue);
    });

    test('out of range is rejected', () {
      expect(ok(-0.25), isFalse);
      expect(ok(15.25), isFalse);
      expect(ok(double.nan), isFalse);
      expect(game.validate(start, const SetRateAction(20)).message, contains('between 0% and 15%'));
    });

    test('not a multiple of 0.25 is rejected', () {
      expect(ok(6.3), isFalse);
      expect(ok(6.1), isFalse);
      expect(game.validate(start, const SetRateAction(6.1)).message, contains('0.25'));
    });
  });

  group('crisis, win and lose', () {
    test('inflation above 12 is a crisis that ends the game at once', () {
      final s = start.copyWith(inflation: 11.9, outputGap: 2);
      // π = 11.9 + 0.25·2 = 12.4 > 12
      final result = game.applyTurn(s, const SetRateAction(6), noShock);
      expect(result.state.status, EconomyStatus.crisis);
      expect(result.state.isOver, isTrue);
      final outcome = game.evaluate(result.state);
      expect(outcome.type, OutcomeType.lose);
      expect(outcome.score, 0);
      expect(outcome.summary, contains('inflation'));
    });

    test('unemployment above 10 is a crisis', () {
      // r = 15 − 2 = 13; y = 0.75·(−6) − 0.4·(13 − 1.5) = −9.1 → clamped to −6.
      // With the default Okun 0.5 that gives u = 9, so use a stronger Okun of 0.8.
      final p = const EconomyParams(okun: 0.8);
      final s = EconomyState(
        params: p,
        quarter: 3,
        inflation: 2,
        outputGap: -6,
        unemployment: 9,
        growth: 0,
        policyRate: 15,
        prevRate: 15,
      );
      // u = 6 − 0.8·(−6) = 10.8 > 10
      final next = game.applyTurn(s, const SetRateAction(15), noShock).state;
      expect(next.unemployment, closeTo(10.8, 1e-9));
      expect(next.status, EconomyStatus.crisis);
      expect(game.evaluate(next).summary, contains('unemployment'));
    });

    test('holding the rate at 6 lets inflation run away into a crisis', () {
      final end = playOut(start, (_) => 6, noShock);
      expect(end.status, EconomyStatus.crisis);
      expect(end.inflation, greaterThan(12));
      expect(end.quarter, lessThan(12));
    });

    test('win rule: last 4 quarters average 2–6 and unemployment never above 9', () {
      QuarterLog q(int n, double pi, double u) => QuarterLog(
        quarter: n,
        rateSet: 6,
        rateUsed: 6,
        realRate: 0,
        inflation: pi,
        outputGap: 0,
        unemployment: u,
        growth: 6,
      );
      EconomyState finished(List<QuarterLog> log) =>
          start.copyWith(quarter: 12, status: EconomyStatus.finished, log: log, inflation: log.last.inflation);
      // Early quarters can be high; only the last 4 count: (7 + 5 + 4 + 4) / 4 = 5.
      final good = [for (var i = 1; i <= 8; i++) q(i, 8, 6), q(9, 7, 6), q(10, 5, 6), q(11, 4, 6), q(12, 4, 6)];
      expect(CentralBankGame.recentAverageInflation(finished(good)), closeTo(5, 1e-9));
      expect(CentralBankGame.isWin(finished(good)), isTrue);
      expect(game.evaluate(finished(good)).type, OutcomeType.win);

      // Average (7 + 7 + 6 + 6) / 4 = 6.5 → outside the band.
      final hot = [for (var i = 1; i <= 8; i++) q(i, 4, 6), q(9, 7, 6), q(10, 7, 6), q(11, 6, 6), q(12, 6, 6)];
      expect(CentralBankGame.isWin(finished(hot)), isFalse);
      expect(game.evaluate(finished(hot)).summary, contains('outside'));

      // Unemployment touched 9.5 once → no win, even with perfect inflation.
      final jobless = [for (var i = 1; i <= 12; i++) q(i, 4, i == 3 ? 9.5 : 6)];
      expect(CentralBankGame.isWin(finished(jobless)), isFalse);
      expect(game.evaluate(finished(jobless)).summary, contains('unemployment'));

      // Exactly 9 is still allowed ("never exceeded 9").
      final edge = [for (var i = 1; i <= 12; i++) q(i, 4, i == 3 ? 9 : 6)];
      expect(CentralBankGame.isWin(finished(edge)), isTrue);
    });

    test('the game finishes after 12 quarters', () {
      final end = playOut(start, taylorRate, noShock);
      expect(end.quarter, 12);
      expect(end.status, EconomyStatus.finished);
    });
  });

  group('score', () {
    QuarterLog q(double pi, double u) => QuarterLog(
      quarter: 1,
      rateSet: 6,
      rateUsed: 6,
      realRate: 0,
      inflation: pi,
      outputGap: 0,
      unemployment: u,
      growth: 6,
    );

    test('DESIGN formula with weights 2 and 3: max(0, 100 − 2·Σ|π − 4| − 3·Σ max(0, u − 7))', () {
      const design = EconomyParams(inflationWeight: 2, unemploymentWeight: 3);
      final s = EconomyState(
        params: design,
        quarter: 3,
        inflation: 3,
        outputGap: 0,
        unemployment: 6,
        growth: 6,
        policyRate: 6,
        prevRate: 6,
        status: EconomyStatus.finished,
        // |6−4| + |5−4| + |3−4| = 4 → −8;  (8−7) + 0 + 0 = 1 → −3
        log: [q(6, 8), q(5, 6.5), q(3, 6)],
      );
      expect(CentralBankGame.score(s), closeTo(100 - 8 - 3, 1e-9));
    });

    test('default weights (1.25 and 3) and the floor at 0', () {
      final s = start.copyWith(status: EconomyStatus.finished, log: [q(6, 8), q(5, 6.5), q(3, 6)]);
      expect(CentralBankGame.score(s), closeTo(100 - 1.25 * 4 - 3 * 1, 1e-9));
      final awful = start.copyWith(status: EconomyStatus.finished, log: [for (var i = 0; i < 12; i++) q(11, 9.5)]);
      expect(CentralBankGame.score(awful), 0);
    });
  });

  test('a seeded game is reproducible', () {
    List<String> play(int seed) {
      final rng = SeededRandom(seed);
      final s = playOut(game.initialState(const GameConfig.empty(Difficulty.normal), rng), taylorRate, rng);
      return [for (final q in s.log) '${q.quarter}:${q.inflation}/${q.unemployment}/${q.shockId}'];
    }

    expect(play(2026), play(2026));
    expect(play(2026), isNotEmpty);
  });

  test('a reasonable strategy (Taylor rule) gets a meaningful score (PLAN §3 fix 3)', () {
    final rng = SeededRandom(2026);
    final end = playOut(game.initialState(const GameConfig.empty(Difficulty.normal), rng), taylorRate, rng);
    final outcome = game.evaluate(end);
    // ignore: avoid_print
    print(
      'Taylor rule, seed 2026: ${outcome.type.name}, score ${outcome.score.toStringAsFixed(1)}, '
      'shocks ${end.log.where((q) => q.shockId != null).map((q) => q.shockId).toList()}',
    );
    expect(outcome.type, OutcomeType.win);
    expect(outcome.score, inInclusiveRange(50, 95));

    // And over many seeds it usually wins with a mid-range score.
    var wins = 0;
    var total = 0.0;
    for (var seed = 0; seed < 100; seed++) {
      final r = SeededRandom(seed);
      final s = playOut(game.initialState(const GameConfig.empty(Difficulty.normal), r), taylorRate, r);
      if (CentralBankGame.isWin(s)) wins++;
      total += CentralBankGame.score(s);
    }
    // ignore: avoid_print
    print('Taylor rule over 100 seeds: $wins wins, average score ${(total / 100).toStringAsFixed(1)}');
    expect(wins, greaterThan(60));
    expect(total / 100, greaterThan(50));
  });

  test('the JSON config loads, has the four shocks, and Hard has more shocks', () {
    final json = jsonDecode(File('assets/config/central_bank.json').readAsStringSync()) as Map<String, dynamic>;
    final normal = EconomyParams.fromConfig(GameConfig.fromJson(json, Difficulty.normal));
    final hard = EconomyParams.fromConfig(GameConfig.fromJson(json, Difficulty.hard));
    final easy = EconomyParams.fromConfig(GameConfig.fromJson(json, Difficulty.easy));
    expect(normal.targetInflation, 4.0);
    expect(normal.neutralRealRate, 1.5);
    expect(normal.persistence, 0.75);
    expect(normal.rateSensitivity, 0.4);
    expect(normal.phillipsSlope, 0.25);
    expect(normal.okun, 0.5);
    expect(normal.startInflation, 6.5);
    expect(normal.startRate, 6.0);
    expect(normal.quarters, 12);
    expect(normal.shockProbability, 0.3);
    expect(normal.inflationWeight, 1.25);
    expect(normal.unemploymentWeight, 3);
    expect(normal.shocks.map((s) => s.id), ['oil_spike', 'good_monsoon', 'global_slowdown', 'investment_boom']);
    expect(normal.shocks[0].inflation, 1.0);
    expect(normal.shocks[1].inflation, -0.7);
    expect(normal.shocks[2].outputGap, -1.0);
    expect(normal.shocks[3].outputGap, 0.8);
    expect(hard.shockProbability, greaterThan(normal.shockProbability));
    expect(easy.shockProbability, lessThan(normal.shockProbability));
    // Hard changes only the starting inflation; the other start values are kept.
    expect(hard.startRate, 6.0);
  });

  test('charts: inflation with a 2–6 target band, rate, unemployment and growth', () {
    final s1 = game.applyTurn(start, const SetRateAction(7), noShock).state;
    final series = game.charts([start, s1]);
    expect(series.map((c) => c.group).toSet(), {
      'Inflation (%)',
      'Interest rate (%)',
      'Unemployment (%)',
      'Growth (%)',
    });
    final band = series.where((c) => c.group == 'Inflation (%)' && c.role == SeriesRole.target);
    expect(band.map((c) => c.points.first.y).toSet(), {2.0, 6.0});
    expect(series.firstWhere((c) => c.id == 'inflation').points.map((p) => p.y), [6.5, 6.75]);
    expect(series.firstWhere((c) => c.id == 'rate').points.map((p) => p.y), [6, 7]);
  });

  test('every turn explains the delay; a big jump gets a warning', () {
    final calm = game.applyTurn(start, const SetRateAction(6.5), noShock);
    expect(calm.insights.first.title, 'Thermostat with a delay');
    expect(calm.insights.first.body, contains('6.00%'));
    final jump = game.applyTurn(start, const SetRateAction(10), noShock);
    expect(jump.insights.map((i) => i.title), contains('Big move!'));
  });
}
