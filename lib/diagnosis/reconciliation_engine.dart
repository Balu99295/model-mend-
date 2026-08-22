import '../core/constants/thresholds.dart';
import '../core/models/health_models.dart';
import '../ml/drift_detector.dart';
import '../feedback/feedback_analyzer.dart';

/// Reconciles telemetry (drift) signals with human (feedback) signals into
/// a single degradation score + severity. This is deliberately NOT "trust
/// whichever signal is worse" — it explicitly reasons about agreement vs
/// conflict between the two, per spec section 9.
class ReconciliationEngine {
  ReconciliationResult reconcile({
    required DriftSignal drift,
    required FeedbackSignal feedback,
    required int totalInferences,
    required bool recentAnomalyFlag,
  }) {
    if (!drift.hasEnoughData) {
      return ReconciliationResult(
        healthStatus: Severity.healthy,
        degradationScore: 0.0,
        confidenceDrift: 0.0,
        feedbackRate: feedback.negativeFeedbackRate,
        signalAgreement: 'INSUFFICIENT_DATA',
        severity: Severity.healthy,
        evidence: const ['Not enough inference history yet to assess model health.'],
        drift: drift,
        feedback: feedback,
        totalInferences: totalInferences,
      );
    }

    final confidenceDriftScore = DriftDetector.normalizedScore(drift.confidenceDriftPercent);
    final negativeFeedbackScore = FeedbackAnalyzer.normalizedScore(feedback);
    final errorPatternScore = drift.predictionDistributionChanged ? 0.8 : 0.1;
    final recentAnomalyScore = recentAnomalyFlag ? 1.0 : 0.0;

    var degradationScore = Thresholds.weightConfidenceDrift * confidenceDriftScore +
        Thresholds.weightNegativeFeedback * negativeFeedbackScore +
        Thresholds.weightErrorPattern * errorPatternScore +
        Thresholds.weightRecentAnomaly * recentAnomalyScore;
    degradationScore = degradationScore.clamp(0.0, 1.0);

    final agreement = _describeAgreement(
      driftHigh: confidenceDriftScore > 0.5,
      feedbackHigh: negativeFeedbackScore > 0.5,
      recentConfidence: drift.recentConfidence,
    );

    final severity = severityFromScore(degradationScore);
    final evidence = _buildEvidence(drift, feedback, degradationScore);

    return ReconciliationResult(
      healthStatus: severity,
      degradationScore: degradationScore,
      confidenceDrift: drift.confidenceDriftPercent,
      feedbackRate: feedback.recentNegativeFeedbackRate,
      signalAgreement: agreement,
      severity: severity,
      evidence: evidence,
      drift: drift,
      feedback: feedback,
      totalInferences: totalInferences,
    );
  }

  /// The key "don't just trust one signal" logic from spec section 9:
  /// high-confidence + negative feedback reads differently than
  /// low-confidence + negative feedback.
  String _describeAgreement({
    required bool driftHigh,
    required bool feedbackHigh,
    required double recentConfidence,
  }) {
    if (driftHigh && feedbackHigh) return 'AGREE: telemetry and feedback both indicate degradation';
    if (!driftHigh && !feedbackHigh) return 'AGREE: telemetry and feedback both look healthy';
    if (!driftHigh && feedbackHigh && recentConfidence > 0.85) {
      return 'CONFLICT: high model confidence but negative user feedback — '
          'suggests the model is confidently wrong, not just uncertain';
    }
    if (driftHigh && !feedbackHigh) {
      return 'CONFLICT: confidence has dropped but users are not yet reporting problems — '
          'possible early warning ahead of user-visible impact';
    }
    return 'PARTIAL_AGREEMENT';
  }

  List<String> _buildEvidence(DriftSignal drift, FeedbackSignal feedback, double score) {
    final evidence = <String>[];
    if (drift.confidenceDriftPercent.abs() >= 1) {
      evidence.add(
        'Confidence ${drift.confidenceDriftPercent >= 0 ? "decreased" : "increased"} by '
        '${drift.confidenceDriftPercent.abs().toStringAsFixed(1)}% vs baseline '
        '(${(drift.baselineConfidence * 100).toStringAsFixed(0)}% -> ${(drift.recentConfidence * 100).toStringAsFixed(0)}%).',
      );
    }
    if (drift.predictionDistributionChanged) {
      evidence.add('Recent prediction distribution differs notably from baseline.');
    }
    if (feedback.totalFeedback > 0) {
      evidence.add(
        'Recent negative feedback rate is ${(feedback.recentNegativeFeedbackRate * 100).toStringAsFixed(0)}% '
        '(overall: ${(feedback.negativeFeedbackRate * 100).toStringAsFixed(0)}%).',
      );
    }
    if (evidence.isEmpty) {
      evidence.add('No significant drift or negative feedback detected.');
    }
    return evidence;
  }
}
