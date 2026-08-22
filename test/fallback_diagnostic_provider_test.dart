import 'package:flutter_test/flutter_test.dart';
import 'package:modelmend/core/models/health_models.dart';
import 'package:modelmend/diagnosis/genai_service.dart';

DiagnosticContext _ctx({
  double baseline = 0.90,
  double recent = 0.90,
  double dropPercent = 0.0,
  int total = 50,
  int negCount = 0,
  double negRate = 0.0,
  double recentNegRate = 0.0,
  bool distributionChanged = false,
  double score = 0.1,
  Severity severity = Severity.healthy,
  String agreement = 'AGREE: telemetry and feedback both look healthy',
}) {
  return DiagnosticContext(
    baselineConfidence: baseline,
    recentConfidence: recent,
    confidenceDropPercent: dropPercent,
    totalInferences: total,
    negativeFeedbackCount: negCount,
    negativeFeedbackRate: negRate,
    recentNegativeFeedbackRate: recentNegRate,
    predictionDistributionChanged: distributionChanged,
    degradationScore: score,
    severity: severity,
    signalAgreement: agreement,
  );
}

void main() {
  final provider = FallbackDiagnosticProvider();

  group('FallbackDiagnosticProvider', () {
    test('reports INSUFFICIENT_EVIDENCE with very little history', () async {
      final result = await provider.diagnose(_ctx(total: 3));
      expect(result.rootCause, RootCause.insufficientEvidence);
      expect(result.fromLLM, isFalse);
    });

    test('reasons only from supplied evidence — never invents numbers', () async {
      final ctx = _ctx(dropPercent: 29.7, recentNegRate: 0.32, distributionChanged: true);
      final result = await provider.diagnose(ctx);
      // Every numeric claim in the evidence must trace back to the context.
      expect(result.evidence.any((e) => e.contains('29.7')), isTrue);
      expect(result.evidence.any((e) => e.contains('32')), isTrue);
    });

    test('severe drift + severe negative feedback -> INPUT_DATA_DRIFT', () async {
      final result = await provider.diagnose(_ctx(dropPercent: 29.7, recentNegRate: 0.32));
      expect(result.rootCause, RootCause.inputDataDrift);
    });

    test('severe drift alone (feedback not yet caught up) -> MODEL_CONFIDENCE_DEGRADATION', () async {
      final result = await provider.diagnose(_ctx(dropPercent: 20, recentNegRate: 0.05));
      expect(result.rootCause, RootCause.modelConfidenceDegradation);
    });

    test('high confidence but bad feedback -> USER_FEEDBACK_ANOMALY', () async {
      final result = await provider.diagnose(_ctx(dropPercent: 2, recentNegRate: 0.5));
      expect(result.rootCause, RootCause.userFeedbackAnomaly);
    });

    test('distribution shift + severe drift -> PREDICTION_DISTRIBUTION_SHIFT', () async {
      final result = await provider.diagnose(
        _ctx(dropPercent: 25, recentNegRate: 0.1, distributionChanged: true),
      );
      expect(result.rootCause, RootCause.predictionDistributionShift);
    });

    test('healthy signals produce low diagnostic confidence, not a false alarm', () async {
      final result = await provider.diagnose(_ctx());
      expect(result.rootCause, RootCause.insufficientEvidence);
      expect(result.confidence, lessThan(0.5));
    });
  });
}
