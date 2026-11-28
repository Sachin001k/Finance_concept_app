import 'dart:convert';
import 'dart:io';

import 'package:econplay/core/engine/game_config.dart';
import 'package:econplay/core/engine/game_outcome.dart';
import 'package:econplay/core/random/random_source.dart';
import 'package:econplay/games/startup_stall/domain/cost_model.dart';
import 'package:econplay/games/startup_stall/domain/day_conditions.dart';
import 'package:econplay/games/startup_stall/domain/stall_action.dart';
import 'package:econplay/games/startup_stall/domain/stall_demand.dart';
import 'package:econplay/games/startup_stall/domain/stall_rules.dart';
import 'package:econplay/games/startup_stall/domain/stall_state.dart';
import 'package:econplay/games/startup_stall/domain/startup_stall_game.dart';
import 'package:flutter_test/flutter_test.dart';

/// Dice that always rolls the same number.
/// 0.5 → normal weather, no exam, forecast right, noise exactly in the middle (1.0).
class FixedRandom extends RandomSource {
  FixedRandom(this.value);
  final double value;
  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => 0;
}

const normalDay = DayConditions(weather: Weather.normal, examDay: false, forecast: Weather.normal);

DailyPlanAction plan(double price, int quantity) => DailyPlanAction(price: price, quantity: quantity);

void main() {
  const game = StartupStallGame();
  const rules = StallRules();
  const cost = CostModel(fixed: 200, variablePerUnit: 15);
  final demand = StallDemand.fromRules(rules);
  final start = game.initialState(const GameConfig.empty(Difficulty.normal), FixedRandom(0.5));
  final average = FixedRandom(0.5);

  test('defaults match DESIGN §7.3', () {
    expect(start.day, 1);
    expect(start.cash, 500);
    expect(rules.days, 15);
    expect(rules.fixedCostPerDay, 200);
    expect(rules.variableCostPerUnit, 15);
    expect([rules.demandA, rules.demandB], [80, 1.5]);
    expect(rules.forecastAccuracy, 0.8);
    // Roll 0.5 → normal weather, no exam, forecast right.
    expect(start.next.weather, Weather.normal);
    expect(start.next.examDay, isFalse);
    expect(start.next.forecast, Weather.normal);
  });

  test('(a) F 200, v 15, P 25 → break-even 20 cups', () {
    // 200 / (25 − 15) = 20 exactly.
    expect(cost.breakEvenQty(25), 20);
    // Rounds UP: 200 / (35 − 15) = 10; 200 / (34 − 15) = 10.5 → 11.
    expect(cost.breakEvenQty(35), 10);
    expect(cost.breakEvenQty(34), 11);
  });

  group('(b) P 35, normal weather, noise 1.0', () {
    test('N = round(27.5) = 28 (Dart rounds halves away from zero)', () {
      expect(demand.baseDemand(35), 27.5);
      expect(demand.customersWith(35, normalDay, noise: 1.0), 28);
    });

    test('profit = 35·28 − 200 − 15·28 = ₹360 when quantity = 28', () {
      final s = start.copyWith(next: normalDay);
      final report = StartupStallGame.planDay(s, plan(35, 28), conditions: normalDay, noise: 1.0);
      expect(report.customers, 28);
      expect(report.sold, 28);
      expect(report.unsold, 0);
      expect(report.revenue, 980);
      expect(report.cost, 200 + 15 * 28);
      expect(report.profit, 360);
      expect(report.breakEvenQty, 10);
    });

    test('applyTurn with average luck gives the same ₹360 and moves to day 2', () {
      final result = game.applyTurn(start.copyWith(next: normalDay), plan(35, 28), average);
      expect(result.state.reports.single.customers, 28);
      expect(result.state.reports.single.profit, closeTo(360, 1e-9));
      expect(result.state.cash, closeTo(860, 1e-9));
      expect(result.state.day, 2);
      expect(result.state.status, StallStatus.playing);
      expect(result.insights.any((i) => i.body.contains('You sold 28, so 18 cups made profit')), isTrue);
    });
  });

  test('(c) P ≤ v → break-even "never"', () {
    expect(cost.breakEvenQty(15), isNull);
    expect(cost.breakEvenQty(10), isNull);
    final result = game.applyTurn(start, plan(15, 10), average);
    expect(result.insights.any((i) => i.title == 'Break-even: never'), isTrue);
  });

  group('(d) bankrupt detection', () {
    test('cash below the rent after a day → bankrupt and lose', () {
      // ₹250 cash, price ₹5, 10 cups: revenue 50, cost 200 + 150 = 350 → cash −50.
      final s = start.copyWith(cash: 250);
      final result = game.applyTurn(s, plan(5, 10), average);
      expect(result.state.cash, -50);
      expect(result.state.status, StallStatus.bankrupt);
      expect(result.state.isOver, isTrue);
      expect(result.state.day, 1);
      final outcome = game.evaluate(result.state);
      expect(outcome.type, OutcomeType.lose);
      expect(outcome.summary, contains('bankrupt'));
    });

    test('ending with cash exactly equal to the rent is not bankrupt', () {
      // ₹400, make 0 cups: profit = 0 − 200 rent → ₹200 left = one more day of rent.
      final s = start.copyWith(cash: 400);
      final result = game.applyTurn(s, plan(30, 0), average);
      expect(result.state.cash, 200);
      expect(result.state.status, StallStatus.playing);
    });

    test('a break-even day (sold = 20 at ₹25) keeps cash the same', () {
      // 20 cups at ₹25: revenue 500, cost 200 + 300 = 500, profit 0.
      final s = start.copyWith(cash: 400, next: normalDay);
      final result = game.applyTurn(s, plan(25, 20), average);
      expect(result.state.reports.single.profit, 0);
      expect(result.state.cash, 400);
    });
  });

  group('validation', () {
    test("can't buy ingredients you can't afford (v × q ≤ cash)", () {
      // ₹500 buys at most 33 cups at ₹15.
      expect(StartupStallGame.maxAffordableQuantity(start), 33);
      expect(game.validate(start, plan(30, 33)).isValid, isTrue);
      final tooMany = game.validate(start, plan(30, 34));
      expect(tooMany.isValid, isFalse);
      expect(tooMany.message, contains('at most 33 cups'));
    });

    test('price must be within range and quantity ≥ 0', () {
      expect(game.validate(start, plan(4, 10)).isValid, isFalse);
      expect(game.validate(start, plan(61, 10)).isValid, isFalse);
      expect(game.validate(start, plan(5, 0)).isValid, isTrue);
      expect(game.validate(start, plan(30, -1)).isValid, isFalse);
    });
  });

  group('winning and score', () {
    test('15 good days with cash > start cash wins; score = final cash − start cash', () {
      var s = start;
      while (!s.isOver) {
        // ₹34 (the best price): 29 customers on an average day, make exactly 29.
        s = game.applyTurn(s, plan(34, 29), average).state;
      }
      expect(s.reports, hasLength(15));
      expect(s.status, StallStatus.won);
      // Each day: 34·29 − 200 − 15·29 = 986 − 635 = ₹351.
      expect(s.cash, closeTo(500 + 15 * 351, 1e-6));
      final outcome = game.evaluate(s);
      expect(outcome.type, OutcomeType.win);
      expect(outcome.score, closeTo(15 * 351, 1e-6));
    });

    test('surviving 15 days but not finishing above start cash loses', () {
      // Last day, ₹450, break-even day (profit 0) → 450 ≤ 500.
      final s = start.copyWith(day: 15, cash: 450, next: normalDay);
      final result = game.applyTurn(s, plan(25, 20), average);
      expect(result.state.status, StallStatus.noProfit);
      final outcome = game.evaluate(result.state);
      expect(outcome.type, OutcomeType.lose);
      expect(outcome.score, -50);
    });
  });

  group('weather and forecast', () {
    test('sunny × 1.2, rainy × 0.6, exam × 0.7', () {
      const sunny = DayConditions(weather: Weather.sunny, examDay: false, forecast: Weather.sunny);
      const rainyExam = DayConditions(weather: Weather.rainy, examDay: true, forecast: Weather.normal);
      // 80 − 1.5·30 = 35 base customers.
      expect(demand.customersWith(30, sunny, noise: 1.0), 42); // 35 × 1.2
      expect(demand.customersWith(30, rainyExam, noise: 1.0), 15); // 35 × 0.6 × 0.7 = 14.7
      expect(demand.customersWith(60, normalDay, noise: 1.0), 0); // 80 − 90 < 0 → 0
    });

    test('Easy forecasts are always right', () {
      const easy = StallRules(forecastAccuracy: 1.0);
      final rng = SeededRandom(7);
      for (var i = 0; i < 200; i++) {
        expect(StartupStallGame.drawConditions(easy, rng).forecastWasRight, isTrue);
      }
    });

    test('a wrong forecast names a different weather', () {
      // Roll 0.9: rainy weather, no exam, forecast wrong (0.9 ≥ 0.8).
      final c = StartupStallGame.drawConditions(rules, FixedRandom(0.9));
      expect(c.weather, Weather.rainy);
      expect(c.forecastWasRight, isFalse);
    });

    test('the result reveals the real weather vs the forecast', () {
      const surprise = DayConditions(weather: Weather.rainy, examDay: true, forecast: Weather.sunny);
      final result = game.applyTurn(start.copyWith(next: surprise), plan(30, 20), average);
      expect(result.events.first.id, 'weather_rainy');
      expect(result.events.first.title, contains('forecast said Sunny'));
      expect(result.events.map((e) => e.id), contains('exam_day'));
      expect(result.state.reports.single.conditions.weather, Weather.rainy);
    });
  });

  test('best price with defaults ≈ ₹34', () {
    expect(demand.bestPrice(15), closeTo(34.17, 0.01));
  });

  test('preview uses the forecast weather, not the secret real weather', () {
    const secret = DayConditions(weather: Weather.rainy, examDay: false, forecast: Weather.sunny);
    final p = StartupStallGame.previewIfForecastRight(start.copyWith(next: secret), plan(30, 50));
    expect(p.customers, 42); // sunny: 35 × 1.2
  });

  test('a seeded 15-day run is reproducible', () {
    List<String> play(int seed) {
      final rng = SeededRandom(seed);
      var s = game.initialState(const GameConfig.empty(Difficulty.normal), rng);
      final out = <String>[];
      while (!s.isOver) {
        final q = StartupStallGame.maxAffordableQuantity(s).clamp(0, 30);
        s = game.applyTurn(s, plan(34, q), rng).state;
        final d = s.reports.last;
        out.add('${d.day}:${d.conditions.weather.name}/${d.conditions.forecast.name}/${d.customers}/${s.cash}');
      }
      return out;
    }

    expect(play(2026), play(2026));
    expect(play(2026), isNotEmpty);
  });

  test('the JSON config loads; Hard forecasts are less accurate', () {
    final json = jsonDecode(File('assets/config/startup_stall.json').readAsStringSync()) as Map<String, dynamic>;
    final easy = StallRules.fromConfig(GameConfig.fromJson(json, Difficulty.easy));
    final normal = StallRules.fromConfig(GameConfig.fromJson(json, Difficulty.normal));
    final hard = StallRules.fromConfig(GameConfig.fromJson(json, Difficulty.hard));
    expect(normal.startCash, 500);
    expect(normal.fixedCostPerDay, 200);
    expect(normal.variableCostPerUnit, 15);
    expect(normal.sunnyMultiplier, 1.2);
    expect(normal.rainyProbability, 0.2);
    expect(normal.examMultiplier, 0.7);
    expect([easy.forecastAccuracy, normal.forecastAccuracy, hard.forecastAccuracy], [1.0, 0.8, 0.6]);
  });

  test('charts: cash line starts at start cash; revenue and cost per day', () {
    final s1 = game.applyTurn(start.copyWith(next: normalDay), plan(35, 28), average).state;
    final series = game.charts([start, s1]);
    final cash = series.firstWhere((c) => c.id == 'cash');
    expect(cash.points.map((p) => p.y), [500, closeTo(860, 1e-9)]);
    expect(series.firstWhere((c) => c.id == 'revenue').points.single.y, 980);
    expect(series.firstWhere((c) => c.id == 'total_cost').points.single.y, 620);
  });
}
