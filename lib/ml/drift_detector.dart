import 'dart:math';

import '../core/constants/thresholds.dart';
import '../core/models/health_models.dart';
import '../core/models/inference_record.dart';

/// Lightweight, on-device statistical drift detection. No training at
/// runtime — just baseline-vs-recent comparison + basic stats, per spec.
class DriftDetector {
  /// [oldestFirst] must be ordered oldest -> newest.
  DriftSignal analyze(List<InferenceRecord> oldestFirst) {
    if (oldestFirst.length < Thresholds.minInferencesForDrift) {
      return DriftSignal.insufficient();
    }

    final baselineSlice = oldestFirst.take(Thresholds.baselineWindow).toList();
    final recentSlice = oldestFirst.reversed.take(Thresholds.recentWindow).toList();

    final baselineConfidence = _mean(baselineSlice.map((e) => e.confidence));
    final recentConfidence = _mean(recentSlice.map((e) => e.confidence));
    final movingAverage = _mean(oldestFirst.map((e) => e.confidence));
    final stdDev = _stdDev(oldestFirst.map((e) => e.confidence).toList(), movingAverage);

    final driftPercent = baselineConfidence == 0
        ? 0.0
        : ((baselineConfidence - recentConfidence) / baselineConfidence) * 100.0;

    final baselineLabels = baselineSlice.map((e) => e.prediction).toSet();
    final recentLabels = recentSlice.map((e) => e.prediction).toSet();
    final distributionChanged = _distributionShiftDetected(baselineSlice, recentSlice, baselineLabels.union(recentLabels));

    return DriftSignal(
      baselineConfidence: baselineConfidence,
      recentConfidence: recentConfidence,
      movingAverage: movingAverage,
      confidenceDriftPercent: driftPercent.clamp(-100.0, 100.0),
      stdDev: stdDev,
      predictionDistributionChanged: distributionChanged,
      hasEnoughData: true,
    );
  }

  bool _distributionShiftDetected(
    List<InferenceRecord> baseline,
    List<InferenceRecord> recent,
    Set<String> allLabels,
  ) {
    if (baseline.isEmpty || recent.isEmpty) return false;
    for (final label in allLabels) {
      final baseShare = baseline.where((e) => e.prediction == label).length / baseline.length;
      final recentShare = recent.where((e) => e.prediction == label).length / recent.length;
      if ((baseShare - recentShare).abs() > 0.25) return true; // >25pp shift in any class
    }
    return false;
  }

  double _mean(Iterable<double> values) {
    if (values.isEmpty) return 0.0;
    return values.reduce((a, b) => a + b) / values.length;
  }

  double _stdDev(List<double> values, double mean) {
    if (values.length < 2) return 0.0;
    final variance = values.map((v) => pow(v - mean, 2)).reduce((a, b) => a + b) / values.length;
    return sqrt(variance);
  }

  /// Maps a drift percent to a normalized 0.0-1.0 score for reconciliation.
  static double normalizedScore(double driftPercent) {
    final fraction = driftPercent / 100.0;
    if (fraction <= Thresholds.driftHealthy) return (fraction / Thresholds.driftHealthy) * 0.25;
    if (fraction <= Thresholds.driftWarning) {
      return 0.25 + ((fraction - Thresholds.driftHealthy) / (Thresholds.driftWarning - Thresholds.driftHealthy)) * 0.25;
    }
    if (fraction <= Thresholds.driftDegraded) {
      return 0.50 + ((fraction - Thresholds.driftWarning) / (Thresholds.driftDegraded - Thresholds.driftWarning)) * 0.25;
    }
    return min(1.0, 0.75 + ((fraction - Thresholds.driftDegraded) / Thresholds.driftDegraded) * 0.25);
  }
}
