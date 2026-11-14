import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens the SQLite database file on the phone and creates the tables.
///
/// Everything stays on the device: no internet, no accounts.
class AppDatabase {
  AppDatabase._(this.db);

  /// Bump this when the tables change, and add the change in [_onUpgrade].
  static const int schemaVersion = 1;

  final Database db;

  /// Opens (or creates) `econplay.db`.
  ///
  /// Tests pass [factory] = `databaseFactoryFfi` and [path] =
  /// `inMemoryDatabasePath` so they run on a laptop without a phone.
  static Future<AppDatabase> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'econplay.db');
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        // SQLite ignores FOREIGN KEY rules unless this is switched on.
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return AppDatabase._(db);
  }

  /// Runs once, the first time the app opens. Tables from DESIGN.md §8.1.
  static Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch()
      ..execute('''
        CREATE TABLE sessions (
          id TEXT PRIMARY KEY,
          game_id TEXT NOT NULL,
          player_name TEXT NOT NULL,
          difficulty TEXT NOT NULL,
          seed INTEGER NOT NULL,
          app_version TEXT NOT NULL,
          started_at INTEGER NOT NULL,
          ended_at INTEGER,
          outcome TEXT,
          score REAL,
          turns_played INTEGER NOT NULL DEFAULT 0
        )''')
      ..execute('''
        CREATE TABLE turns (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          session_id TEXT NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
          turn_no INTEGER NOT NULL,
          action_json TEXT NOT NULL,
          state_json TEXT NOT NULL,
          events_json TEXT NOT NULL,
          created_at INTEGER NOT NULL
        )''')
      ..execute('CREATE INDEX idx_sessions_game ON sessions(game_id)')
      ..execute('CREATE INDEX idx_turns_session ON turns(session_id)');
    await batch.commit(noResult: true);
  }

  /// Runs when [schemaVersion] goes up. Rule: never drop tables (players
  /// would lose their history); only add columns or tables.
  static Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // No upgrades yet — version 1 is the first.
  }

  Future<void> close() => db.close();
}
