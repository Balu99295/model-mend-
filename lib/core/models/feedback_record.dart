enum FeedbackType { correct, incorrect }

enum FeedbackCategory { wrongPrediction, wrongCategory, lowConfidence, other, none }

class FeedbackRecord {
  final int? id;
  final int inferenceId;
  final DateTime timestamp;
  final FeedbackType feedbackType;
  final FeedbackCategory category;
  final String? comment;

  FeedbackRecord({
    this.id,
    required this.inferenceId,
    required this.timestamp,
    required this.feedbackType,
    this.category = FeedbackCategory.none,
    this.comment,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'inference_id': inferenceId,
        'timestamp': timestamp.toIso8601String(),
        'feedback_type': feedbackType.name,
        'category': category.name,
        'comment': comment,
      };

  factory FeedbackRecord.fromMap(Map<String, dynamic> m) => FeedbackRecord(
        id: m['id'] as int?,
        inferenceId: m['inference_id'] as int,
        timestamp: DateTime.parse(m['timestamp'] as String),
        feedbackType: FeedbackType.values.firstWhere((e) => e.name == m['feedback_type']),
        category: FeedbackCategory.values.firstWhere(
          (e) => e.name == (m['category'] ?? 'none'),
          orElse: () => FeedbackCategory.none,
        ),
        comment: m['comment'] as String?,
      );
}
