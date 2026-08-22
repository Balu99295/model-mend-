import '../../core/models/health_models.dart';
import '../database/app_database.dart';

class AlertRepository {
  final _dbProvider = AppDatabase.instance;

  Future<int> insert(AlertRecord alert) async {
    final db = await _dbProvider.database;
    return db.insert('alerts', alert.toMap()..remove('id'));
  }

  Future<List<AlertRecord>> recent({int limit = 20}) async {
    final db = await _dbProvider.database;
    final rows = await db.query('alerts', orderBy: 'id DESC', limit: limit);
    return rows.map(AlertRecord.fromMap).toList();
  }
}
