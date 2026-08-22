import '../core/constants/thresholds.dart';
import '../core/models/feedback_record.dart';
import '../core/models/health_models.dart';

/// Turns raw feedback rows into a normalized human-signal summary.
class FeedbackAnalyzer {
  static const int recentWindow = Thresholds.recentWindow;

  FeedbackSignal analyze(List<FeedbackRecord> allOldestFirst) {
    if (allOldestFirst.isEmpty) return FeedbackSignal.empty();

    final total = allOldestFirst.length;
    final negative = allOldestFirst.where((f) => f.feedbackType == FeedbackType.incorrect).length;
    final overallRate = negative / total;

    final recentSlice = allOldestFirst.reversed.take(recentWindow).toList();
    final recentNegative = recentSlice.where((f) => f.feedbackType == FeedbackType.incorrect).length;
    final recentRate = recentSlice.isEmpty ? 0.0 : recentNegative / recentSlice.length;

    return FeedbackSignal(
      totalFeedback: total,
      negativeFeedback: negative,
      negativeFeedbackRate: overallRate,
      recentNegativeFeedbackRate: recentRate,
    );
  }

  /// Normalizes recent negative feedback rate to a 0.0-1.0 score.
  /// >50% recent negative feedback is treated as maximally bad.
  static double normalizedScore(FeedbackSignal signal) {
    if (signal.totalFeedback == 0) return 0.0;
    return (signal.recentNegativeFeedbackRate / 0.50).clamp(0.0, 1.0);
  }
}
