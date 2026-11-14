import '../random/random_source.dart';
import 'game_event.dart';

/// One possible event plus the rules for when it can happen and what it does.
///
/// [S] is the game's state type. Example for Island Choices:
/// ```dart
/// EventCard<IslandState>(
///   event: storm,
///   condition: (s) => s.shelter < 3,          // only hurts without shelter
///   effect: (s) => s.copyWith(food: s.food - 3, water: s.water - 3),
/// )
/// ```
class EventCard<S> {
  const EventCard({required this.event, required this.effect, this.condition});

  final GameEvent event;

  /// Changes the state when the event happens.
  final S Function(S state) effect;

  /// Optional rule: the event can only happen when this returns true.
  final bool Function(S state)? condition;

  bool canOccur(S state) => condition?.call(state) ?? true;

  S apply(S state) => effect(state);
}

/// The pile of possible events for a game.
class EventDeck<S> {
  const EventDeck({required this.cards, this.maxPerTurn = 1});

  final List<EventCard<S>> cards;

  /// Most events that can happen in one turn (usually 1, so turns stay readable).
  final int maxPerTurn;

  /// Goes through the cards in order. Each card that is allowed right now gets
  /// one roll of the dice; stops once [maxPerTurn] events have happened.
  List<EventCard<S>> draw(RandomSource rng, S state) {
    final drawn = <EventCard<S>>[];
    for (final card in cards) {
      if (drawn.length >= maxPerTurn) break;
      if (card.canOccur(state) && rng.chance(card.event.probability)) {
        drawn.add(card);
      }
    }
    return drawn;
  }
}
