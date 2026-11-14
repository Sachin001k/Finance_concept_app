import 'package:econplay/core/engine/game_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final json = <String, dynamic>{
    'gameId': 'market_day',
    'base': {
      'rounds': 8,
      'demandA': 100,
      'showCurves': true,
      'rate': {'fish': 2, 'water': 3},
    },
    'difficulty': {
      'easy': {'shockProbability': 0.2},
      'hard': {
        'showCurves': false,
        'shockProbability': 0.5,
        'rate': {'fish': 1},
      },
    },
    'events': [
      {'id': 'festival', 'probability': 1.0},
    ],
  };

  test('difficulty block overrides base', () {
    final hard = GameConfig.fromJson(json, Difficulty.hard);
    expect(hard.flag('showCurves', fallback: true), isFalse);
    expect(hard.number('shockProbability', fallback: 0), 0.5);
    expect(hard.integer('rounds', fallback: 0), 8);
  });

  test('nested blocks merge instead of being replaced', () {
    final hard = GameConfig.fromJson(json, Difficulty.hard);
    expect(hard.number('rate.fish', fallback: 0), 1);
    expect(hard.number('rate.water', fallback: 0), 3); // kept from base
  });

  test('missing difficulty block just uses base', () {
    final normal = GameConfig.fromJson(json, Difficulty.normal);
    expect(normal.number('demandA', fallback: 0), 100);
    expect(normal.flag('showCurves', fallback: false), isTrue);
  });

  test('missing or wrong-type keys fall back, never crash', () {
    final c = GameConfig.fromJson(json, Difficulty.easy);
    expect(c.number('nope', fallback: 9), 9);
    expect(c.number('rate.nope.deeper', fallback: 4), 4);
    expect(c.integer('showCurves', fallback: 3), 3); // a bool, not a number
    expect(GameConfig.fromJson({'base': 'oops'}, Difficulty.easy).number('x', fallback: 1), 1);
  });

  test('events are passed through', () {
    expect(GameConfig.fromJson(json, Difficulty.easy).events.single['id'], 'festival');
  });

  test('Difficulty.fromName defaults to normal', () {
    expect(Difficulty.fromName('hard'), Difficulty.hard);
    expect(Difficulty.fromName('???'), Difficulty.normal);
    expect(Difficulty.fromName(null), Difficulty.normal);
  });
}
