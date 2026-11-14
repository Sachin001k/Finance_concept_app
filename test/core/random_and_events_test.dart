import 'package:econplay/core/events/event_deck.dart';
import 'package:econplay/core/events/game_event.dart';
import 'package:econplay/core/random/random_source.dart';
import 'package:flutter_test/flutter_test.dart';

/// A fake dice that returns the numbers we give it, in order.
class ScriptedRandom extends RandomSource {
  ScriptedRandom(this.values);
  final List<double> values;
  int _i = 0;
  @override
  double nextDouble() => values[_i++ % values.length];
  @override
  int nextInt(int max) => (nextDouble() * max).floor();
}

GameEvent _event(String id, double p) => GameEvent(id: id, title: id, description: '', probability: p);

void main() {
  group('SeededRandom', () {
    test('same seed gives the same sequence (games are replayable)', () {
      final a = SeededRandom(42);
      final b = SeededRandom(42);
      expect(List.generate(20, (_) => a.nextDouble()), List.generate(20, (_) => b.nextDouble()));
    });

    test('different seeds give different sequences', () {
      expect(SeededRandom(1).nextDouble(), isNot(SeededRandom(2).nextDouble()));
    });

    test('uniform stays inside its range', () {
      final r = SeededRandom(7);
      for (var i = 0; i < 1000; i++) {
        final v = r.uniform(0.9, 1.1);
        expect(v, inInclusiveRange(0.9, 1.1));
      }
    });

    test('chance(0) is never true and chance(1) is always true', () {
      final r = SeededRandom(3);
      for (var i = 0; i < 200; i++) {
        expect(r.chance(0), isFalse);
        expect(r.chance(1), isTrue);
      }
    });
  });

  group('EventDeck', () {
    final storm = EventCard<int>(event: _event('storm', 0.5), effect: (s) => s - 3, condition: (s) => s < 10);
    final rain = EventCard<int>(event: _event('rain', 0.5), effect: (s) => s + 6);

    test('an event triggers when the roll is below its probability', () {
      final deck = EventDeck<int>(cards: [storm, rain]);
      final drawn = deck.draw(ScriptedRandom([0.1, 0.1]), 5);
      expect(drawn.map((c) => c.event.id), ['storm']); // maxPerTurn = 1
      expect(drawn.single.apply(5), 2);
    });

    test('a card whose condition fails is skipped without using a roll', () {
      final deck = EventDeck<int>(cards: [storm, rain]);
      // State 20: storm not allowed, so the first roll (0.1) goes to rain.
      expect(deck.draw(ScriptedRandom([0.1]), 20).map((c) => c.event.id), ['rain']);
    });

    test('respects maxPerTurn', () {
      final deck = EventDeck<int>(cards: [storm, rain], maxPerTurn: 2);
      expect(deck.draw(ScriptedRandom([0.1, 0.1]), 5).length, 2);
    });

    test('no events when every roll is too high', () {
      final deck = EventDeck<int>(cards: [storm, rain]);
      expect(deck.draw(ScriptedRandom([0.9]), 5), isEmpty);
    });
  });
}
