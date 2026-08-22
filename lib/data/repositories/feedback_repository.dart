import '../../core/models/feedback_record.dart';
import '../database/app_database.dart';

class FeedbackRepository {
  final _dbProvider = AppDatabase.instance;

  Future<int> insert(FeedbackRecord record) async {
    final db = await _dbProvider.database;
    return db.insert('feedback', record.toMap()..remove('id'));
  }

  Future<List<FeedbackRecord>> recent({int limit = 50}) async {
    final db = await _dbProvider.database;
    final rows = await db.query('feedback', orderBy: 'id DESC', limit: limit);
    return rows.map(FeedbackRecord.fromMap).toList();
  }

  Future<List<FeedbackRecord>> all() async {
    final db = await _dbProvider.database;
    final rows = await db.query('feedback', orderBy: 'id ASC');
    return rows.map(FeedbackRecord.fromMap).toList();
  }
}
