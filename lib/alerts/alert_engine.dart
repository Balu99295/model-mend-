import '../core/constants/thresholds.dart';
import '../core/models/health_models.dart';
import '../data/repositories/alert_repository.dart';

/// Decides whether a reconciled result + diagnosis should become a
/// persisted, UI-visible alert, and stores it if so. Pure/deterministic
/// path (no LLM call needed to decide THAT an alert fires) keeps latency
/// comfortably under the 10s spec budget — typically well under 2s.
class AlertEngine {
  final _repo = AlertRepository();

  bool shouldAlert(ReconciliationResult r) => r.degradationScore >= Thresholds.alertTriggerScore;

  Future<AlertRecord?> maybeRaiseAlert(
    ReconciliationResult reconciliation,
    DiagnosticResult diagnosis,
  ) async {
    if (!shouldAlert(reconciliation)) return null;

    final alert = AlertRecord(
      timestamp: DateTime.now(),
      severity: reconciliation.severity,
      degradationScore: reconciliation.degradationScore,
      rootCause: diagnosis.rootCause,
      summary: diagnosis.summary,
      evidence: diagnosis.evidence,
      recommendation: diagnosis.recommendation,
    );
    await _repo.insert(alert);
    return alert;
  }

  Future<List<AlertRecord>> recentAlerts({int limit = 20}) => _repo.recent(limit: limit);
}
