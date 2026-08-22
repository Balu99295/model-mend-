import '../core/models/feedback_record.dart';
import '../data/repositories/feedback_repository.dart';

/// Thin facade the UI talks to. Keeps FeedbackScreen decoupled from the
/// repository/database implementation.
class FeedbackService {
  final _repo = FeedbackRepository();

  Future<void> submit({
    required int inferenceId,
    required FeedbackType type,
    FeedbackCategory category = FeedbackCategory.none,
    String? comment,
  }) async {
    await _repo.insert(FeedbackRecord(
      inferenceId: inferenceId,
      timestamp: DateTime.now(),
      feedbackType: type,
      category: category,
      comment: comment,
    ));
  }

  Future<List<FeedbackRecord>> all() => _repo.all();
  Future<List<FeedbackRecord>> recent({int limit = 50}) => _repo.recent(limit: limit);
}
