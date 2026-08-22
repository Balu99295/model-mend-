import 'package:sqflite/sqflite.dart';

import '../../core/models/inference_record.dart';
import '../database/app_database.dart';

class TelemetryRepository {
  final _dbProvider = AppDatabase.instance;

  Future<int> insert(InferenceRecord record) async {
    final db = await _dbProvider.database;
    return db.insert('inferences', record.toMap()..remove('id'));
  }

  /// Most recent [limit] inferences, newest first.
  Future<List<InferenceRecord>> recent({int limit = 50}) async {
    final db = await _dbProvider.database;
    final rows = await db.query('inferences', orderBy: 'id DESC', limit: limit);
    return rows.map(InferenceRecord.fromMap).toList();
  }

  /// Oldest-first list capped at [limit] — used for baseline computation.
  Future<List<InferenceRecord>> oldestFirst({int limit = 200}) async {
    final db = await _dbProvider.database;
    final rows = await db.query('inferences', orderBy: 'id ASC', limit: limit);
    return rows.map(InferenceRecord.fromMap).toList();
  }

  Future<int> count() async {
    final db = await _dbProvider.database;
    final result = await db.rawQuery('SELECT COUNT(*) as c FROM inferences');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<double> averageConfidence() async {
    final db = await _dbProvider.database;
    final result = await db.rawQuery('SELECT AVG(confidence) as a FROM inferences');
    final v = result.first['a'];
    return v == null ? 0.0 : (v as num).toDouble();
  }
}
