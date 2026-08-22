enum Severity { healthy, warning, degraded, critical }

Severity severityFromScore(double score) {
  if (score <= 0.30) return Severity.healthy;
  if (score <= 0.60) return Severity.warning;
  if (score <= 0.80) return Severity.degraded;
  return Severity.critical;
}

String severityLabel(Severity s) {
  switch (s) {
    case Severity.healthy:
      return 'HEALTHY';
    case Severity.warning:
      return 'WARNING';
    case Severity.degraded:
      return 'DEGRADED';
    case Severity.critical:
      return 'CRITICAL';
  }
}

/// Output of DriftDetector: pure telemetry-side signal, no feedback mixed in.
class DriftSignal {
  final double baselineConfidence;
  final double recentConfidence;
  final double movingAverage;
  final double confidenceDriftPercent; // 0-100
  final double stdDev;
  final bool predictionDistributionChanged;
  final bool hasEnoughData;

  DriftSignal({
    required this.baselineConfidence,
    required this.recentConfidence,
    required this.movingAverage,
    required this.confidenceDriftPercent,
    required this.stdDev,
    required this.predictionDistributionChanged,
    required this.hasEnoughData,
  });

  factory DriftSignal.insufficient() => DriftSignal(
        baselineConfidence: 0,
        recentConfidence: 0,
        movingAverage: 0,
        confidenceDriftPercent: 0,
        stdDev: 0,
        predictionDistributionChanged: false,
        hasEnoughData: false,
      );
}

/// Output of FeedbackAnalyzer: pure human-signal side.
class FeedbackSignal {
  final int totalFeedback;
  final int negativeFeedback;
  final double negativeFeedbackRate; // overall
  final double recentNegativeFeedbackRate; // last N feedback entries

  FeedbackSignal({
    required this.totalFeedback,
    required this.negativeFeedback,
    required this.negativeFeedbackRate,
    required this.recentNegativeFeedbackRate,
  });

  factory FeedbackSignal.empty() => FeedbackSignal(
        totalFeedback: 0,
        negativeFeedback: 0,
        negativeFeedbackRate: 0,
        recentNegativeFeedbackRate: 0,
      );
}

/// Final reconciled output — the thing everything downstream (alerts, dashboard,
/// GenAI, explain screen) consumes.
class ReconciliationResult {
  final Severity healthStatus;
  final double degradationScore; // 0.0 - 1.0
  final double confidenceDrift; // percent, 0-100
  final double feedbackRate; // 0-1
  final String signalAgreement; // e.g. "AGREE", "CONFLICT: high-confidence + negative feedback"
  final Severity severity;
  final List<String> evidence;
  final DriftSignal drift;
  final FeedbackSignal feedback;
  final int totalInferences;

  ReconciliationResult({
    required this.healthStatus,
    required this.degradationScore,
    required this.confidenceDrift,
    required this.feedbackRate,
    required this.signalAgreement,
    required this.severity,
    required this.evidence,
    required this.drift,
    required this.feedback,
    required this.totalInferences,
  });
}

enum RootCause {
  inputDataDrift,
  modelConfidenceDegradation,
  predictionDistributionShift,
  possibleModelPipelineIssue,
  userFeedbackAnomaly,
  insufficientEvidence,
}

String rootCauseLabel(RootCause c) {
  switch (c) {
    case RootCause.inputDataDrift:
      return 'Input / Data Drift';
    case RootCause.modelConfidenceDegradation:
      return 'Model Confidence Degradation';
    case RootCause.predictionDistributionShift:
      return 'Prediction Distribution Shift';
    case RootCause.possibleModelPipelineIssue:
      return 'Possible Model Pipeline Issue';
    case RootCause.userFeedbackAnomaly:
      return 'User Feedback Anomaly';
    case RootCause.insufficientEvidence:
      return 'Insufficient Evidence';
  }
}

class DiagnosticResult {
  final RootCause rootCause;
  final double confidence; // 0-1, diagnostic confidence (not model confidence)
  final String summary;
  final List<String> evidence;
  final String recommendation;
  final bool fromLLM; // true if LocalLLMProvider produced this, false if fallback

  DiagnosticResult({
    required this.rootCause,
    required this.confidence,
    required this.summary,
    required this.evidence,
    required this.recommendation,
    required this.fromLLM,
  });
}

class AlertRecord {
  final int? id;
  final DateTime timestamp;
  final Severity severity;
  final double degradationScore;
  final RootCause rootCause;
  final String summary;
  final List<String> evidence;
  final String recommendation;

  AlertRecord({
    this.id,
    required this.timestamp,
    required this.severity,
    required this.degradationScore,
    required this.rootCause,
    required this.summary,
    required this.evidence,
    required this.recommendation,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'severity': severity.name,
        'degradation_score': degradationScore,
        'root_cause': rootCause.name,
        'summary': summary,
        'evidence': evidence.join('|||'),
        'recommendation': recommendation,
      };

  factory AlertRecord.fromMap(Map<String, dynamic> m) => AlertRecord(
        id: m['id'] as int?,
        timestamp: DateTime.parse(m['timestamp'] as String),
        severity: Severity.values.firstWhere((e) => e.name == m['severity']),
        degradationScore: (m['degradation_score'] as num).toDouble(),
        rootCause: RootCause.values.firstWhere((e) => e.name == m['root_cause']),
        summary: m['summary'] as String,
        evidence: (m['evidence'] as String).split('|||').where((e) => e.isNotEmpty).toList(),
        recommendation: m['recommendation'] as String,
      );
}
