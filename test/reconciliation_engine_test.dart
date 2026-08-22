import 'package:flutter_test/flutter_test.dart';
import 'package:modelmend/core/models/health_models.dart';
import 'package:modelmend/diagnosis/reconciliation_engine.dart';

DriftSignal _drift({
  double baseline = 0.90,
  double recent = 0.90,
  double driftPercent = 0.0,
  double stdDev = 0.02,
  bool distributionChanged = false,
  bool hasEnoughData = true,
}) {
  return DriftSignal(
    baselineConfidence: baseline,
    recentConfidence: recent,
    movingAverage: (baseline + recent) / 2,
    confidenceDriftPercent: driftPercent,
    stdDev: stdDev,
    predictionDistributionChanged: distributionChanged,
    hasEnoughData: hasEnoughData,
  );
}

FeedbackSignal _feedback({
  int total = 0,
  int negative = 0,
  double rate = 0.0,
  double recentRate = 0.0,
}) {
  return FeedbackSignal(
    totalFeedback: total,
    negativeFeedback: negative,
    negativeFeedbackRate: rate,
    recentNegativeFeedbackRate: recentRate,
  );
}

void main() {
  final engine = ReconciliationEngine();

  group('ReconciliationEngine', () {
    test('returns HEALTHY with insufficient telemetry data', () {
      final result = engine.reconcile(
        drift: _drift(hasEnoughData: false),
        feedback: _feedback(),
        totalInferences: 3,
        recentAnomalyFlag: false,
      );
      expect(result.severity, Severity.healthy);
      expect(result.signalAgreement, 'INSUFFICIENT_DATA');
    });

    test('stable confidence + no negative feedback stays HEALTHY', () {
      final result = engine.reconcile(
        drift: _drift(driftPercent: 2),
        feedback: _feedback(total: 10, negative: 0, recentRate: 0.0),
        totalInferences: 50,
        recentAnomalyFlag: false,
      );
      expect(result.severity, Severity.healthy);
      expect(result.signalAgreement, contains('AGREE'));
    });

    test('large confidence drop + high negative feedback reaches CRITICAL and agrees', () {
      final result = engine.reconcile(
        drift: _drift(baseline: 0.91, recent: 0.64, driftPercent: 29.7, distributionChanged: true),
        feedback: _feedback(total: 50, negative: 18, rate: 0.18, recentRate: 0.6),
        totalInferences: 100,
        recentAnomalyFlag: true,
      );
      expect(result.degradationScore, greaterThan(0.80));
      expect(result.severity, Severity.critical);
      expect(result.signalAgreement, contains('AGREE'));
    });

    test('high confidence but negative feedback is flagged as CONFLICT, not simply healthy', () {
      final result = engine.reconcile(
        drift: _drift(baseline: 0.92, recent: 0.90, driftPercent: 2),
        feedback: _feedback(total: 30, negative: 20, rate: 0.6, recentRate: 0.65),
        totalInferences: 60,
        recentAnomalyFlag: false,
      );
      expect(result.signalAgreement, contains('CONFLICT'));
      expect(result.signalAgreement, contains('confidently wrong'));
    });

    test('confidence dropping while feedback still looks fine is an early-warning CONFLICT', () {
      final result = engine.reconcile(
        drift: _drift(baseline: 0.92, recent: 0.60, driftPercent: 34.8),
        feedback: _feedback(total: 30, negative: 1, rate: 0.03, recentRate: 0.0),
        totalInferences: 60,
        recentAnomalyFlag: false,
      );
      expect(result.signalAgreement, contains('CONFLICT'));
      expect(result.signalAgreement, contains('early warning'));
    });

    test('degradation score is always clamped to [0, 1]', () {
      final result = engine.reconcile(
        drift: _drift(baseline: 0.95, recent: 0.10, driftPercent: 89.5, distributionChanged: true),
        feedback: _feedback(total: 100, negative: 90, rate: 0.9, recentRate: 1.0),
        totalInferences: 200,
        recentAnomalyFlag: true,
      );
      expect(result.degradationScore, inInclusiveRange(0.0, 1.0));
    });
  });
}
