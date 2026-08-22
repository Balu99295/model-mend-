/// Central, tweakable configuration for drift + reconciliation thresholds.
/// Keeping these in one file makes the whole detection pipeline configurable
/// without touching detector/engine logic.
class Thresholds {
  Thresholds._();

  // --- Confidence drift bands (fraction, not percent) ---
  static const double driftHealthy = 0.08; // < 8%  -> healthy
  static const double driftWarning = 0.15; // 8-15% -> warning
  static const double driftDegraded = 0.25; // 15-25% -> degraded
  // > 25% -> critical

  // --- Rolling window sizes ---
  static const int baselineWindow = 30; // oldest N used as baseline
  static const int recentWindow = 15; // newest N used as "recent"
  static const int minInferencesForDrift = 10;

  // --- Signal reconciliation weights (must sum to 1.0) ---
  static const double weightConfidenceDrift = 0.40;
  static const double weightNegativeFeedback = 0.30;
  static const double weightErrorPattern = 0.20;
  static const double weightRecentAnomaly = 0.10;

  // --- Reconciliation severity bands (0.0 - 1.0 degradation score) ---
  static const double scoreHealthy = 0.30;
  static const double scoreWarning = 0.60;
  static const double scoreDegraded = 0.80;
  // > 0.80 -> critical

  // --- Alerting ---
  static const double alertTriggerScore = scoreWarning; // fire at WARNING+
  static const int alertLatencyBudgetMs = 10000; // spec requirement (<10s)

  // --- Demo simulator confidence ranges ---
  static const List<double> demoNormalConfidenceRange = [0.90, 0.95];
  static const List<double> demoDegradedConfidenceRange = [0.50, 0.70];
}
