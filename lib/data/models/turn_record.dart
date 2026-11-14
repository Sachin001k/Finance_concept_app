import 'dart:convert';

/// One row of the `turns` table: one decision and what happened after it.
class TurnRecord {
  const TurnRecord({
    required this.sessionId,
    required this.turnNo,
    required this.action,
    required this.state,
    required this.events,
    required this.createdAt,
  });

  factory TurnRecord.fromRow(Map<String, Object?> row) => TurnRecord(
    sessionId: row['session_id']! as String,
    turnNo: row['turn_no']! as int,
    action: jsonDecode(row['action_json']! as String) as Map<String, dynamic>,
    state: jsonDecode(row['state_json']! as String) as Map<String, dynamic>,
    events: jsonDecode(row['events_json']! as String) as List<dynamic>,
    createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at']! as int),
  );

  final String sessionId;
  final int turnNo;

  /// The player's decision, e.g. {"price": 30}.
  final Map<String, dynamic> action;

  /// The game state after the turn, e.g. {"cash": 860, "day": 4}.
  final Map<String, dynamic> state;

  /// Events that happened this turn, e.g. [{"id": "storm", ...}].
  final List<dynamic> events;
  final DateTime createdAt;

  /// The columns to insert. Maps are stored as JSON text so any game's data
  /// fits in the same table.
  Map<String, Object?> toRow() => {
    'session_id': sessionId,
    'turn_no': turnNo,
    'action_json': jsonEncode(action),
    'state_json': jsonEncode(state),
    'events_json': jsonEncode(events),
    'created_at': createdAt.millisecondsSinceEpoch,
  };
}
