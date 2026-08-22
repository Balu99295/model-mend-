import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Single sqflite connection for the whole app. Offline-first: no network
/// dependency anywhere in this file. Never loads the full telemetry table
/// into memory unnecessarily — repositories page/limit their own queries.
class AppDatabase {
  AppDatabase._internal();
  static final AppDatabase instance = AppDatabase._internal();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _init();
    return _db!;
  }

  Future<Database> _init() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'modelmend.db');
    return openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE inferences (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp TEXT NOT NULL,
            input_hash TEXT NOT NULL,
            prediction TEXT NOT NULL,
            confidence REAL NOT NULL,
            model_version TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX idx_inf_timestamp ON inferences(timestamp)');

        await db.execute('''
          CREATE TABLE feedback (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            inference_id INTEGER NOT NULL,
            timestamp TEXT NOT NULL,
            feedback_type TEXT NOT NULL,
            category TEXT,
            comment TEXT,
            FOREIGN KEY(inference_id) REFERENCES inferences(id)
          )
        ''');
        await db.execute('CREATE INDEX idx_fb_timestamp ON feedback(timestamp)');

        await db.execute('''
          CREATE TABLE alerts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp TEXT NOT NULL,
            severity TEXT NOT NULL,
            degradation_score REAL NOT NULL,
            root_cause TEXT NOT NULL,
            summary TEXT NOT NULL,
            evidence TEXT NOT NULL,
            recommendation TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX idx_alert_timestamp ON alerts(timestamp)');
      },
    );
  }

  /// Wipes all data — used by "Reset Model Health" in Demo Mode.
  Future<void> resetAll() async {
    final db = await database;
    await db.delete('inferences');
    await db.delete('feedback');
    await db.delete('alerts');
  }
}
