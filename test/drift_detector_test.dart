import 'package:flutter_test/flutter_test.dart';
import 'package:modelmend/core/models/inference_record.dart';
import 'package:modelmend/ml/drift_detector.dart';

InferenceRecord _rec(double confidence, {String prediction = 'churn', int minutesAgo = 0}) {
  return InferenceRecord(
    timestamp: DateTime.now().subtract(Duration(minutes: minutesAgo)),
    inputHash: 'h',
    prediction: prediction,
    confidence: confidence,
    modelVersion: 'demo-v1.0',
  );
}

void main() {
  group('DriftDetector', () {
    test('reports insufficient data below minInferencesForDrift', () {
      final records = List.generate(5, (_) => _rec(0.9));
      final signal = DriftDetector().analyze(records);
      expect(signal.hasEnoughData, isFalse);
    });

    test('detects no drift when confidence is stable', () {
      // 30 baseline + 15 recent, all ~0.9 confidence, oldest-first.
      final records = List.generate(45, (_) => _rec(0.90));
      final signal = DriftDetector().analyze(records);
      expect(signal.hasEnoughData, isTrue);
      expect(signal.confidenceDriftPercent, closeTo(0, 1));
    });

    test('detects a clear confidence drop as positive drift percent', () {
      // Oldest 30 healthy (~0.92), newest 15 degraded (~0.60).
      final baseline = List.generate(30, (_) => _rec(0.92));
      final recent = List.generate(15, (_) => _rec(0.60));
      final records = [...baseline, ...recent];
      final signal = DriftDetector().analyze(records);

      expect(signal.hasEnoughData, isTrue);
      expect(signal.baselineConfidence, closeTo(0.92, 0.01));
      expect(signal.recentConfidence, closeTo(0.60, 0.01));
      expect(signal.confidenceDriftPercent, greaterThan(25)); // well past "critical" band
    });

    test('flags a prediction distribution shift when class mix changes sharply', () {
      final baseline = List.generate(30, (_) => _rec(0.9, prediction: 'no_churn'));
      final recent = List.generate(15, (_) => _rec(0.9, prediction: 'churn'));
      final signal = DriftDetector().analyze([...baseline, ...recent]);
      expect(signal.predictionDistributionChanged, isTrue);
    });

    test('normalizedScore is monotonically non-decreasing with drift percent', () {
      final scores = [0.0, 5.0, 10.0, 20.0, 30.0, 50.0].map(DriftDetector.normalizedScore).toList();
      for (var i = 1; i < scores.length; i++) {
        expect(scores[i], greaterThanOrEqualTo(scores[i - 1]));
      }
      expect(scores.first, closeTo(0.0, 0.001));
      expect(scores.last, lessThanOrEqualTo(1.0));
    });
  });
}
