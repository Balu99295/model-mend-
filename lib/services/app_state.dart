import 'package:flutter/foundation.dart';

import '../alerts/alert_engine.dart';
import '../core/models/feedback_record.dart';
import '../core/models/health_models.dart';
import '../core/models/inference_record.dart';
import '../data/database/app_database.dart';
import '../data/repositories/telemetry_repository.dart';
import '../diagnosis/diagnostic_engine.dart';
import '../diagnosis/reconciliation_engine.dart';
import '../feedback/feedback_analyzer.dart';
import '../feedback/feedback_service.dart';
import '../ml/drift_detector.dart';
import '../ml/health_monitor.dart';
import '../ml/inference_engine.dart';

/// Single app-wide orchestrator. Runs the whole pipeline described in the
/// spec's architecture diagram:
///   Inference -> Telemetry -> DriftDetector + Feedback -> Reconciliation
///   -> DiagnosticEngine -> AlertEngine -> UI
///
/// Kept as a plain ChangeNotifier (no extra state-management package) so the
/// dependency list stays minimal for a hackathon build.
class AppState extends ChangeNotifier {
  final DemoInferenceEngine engine = DemoInferenceEngine();
  final FallbackInferenceEngine fallbackEngine = FallbackInferenceEngine();
  final ModelHealthMonitor healthMonitor = ModelHealthMonitor();
  final TelemetryRepository telemetryRepo = TelemetryRepository();
  final FeedbackService feedbackService = FeedbackService();
  final DriftDetector driftDetector = DriftDetector();
  final FeedbackAnalyzer feedbackAnalyzer = FeedbackAnalyzer();
  final ReconciliationEngine reconciliationEngine = ReconciliationEngine();
  final DiagnosticEngine diagnosticEngine = DiagnosticEngine();
  final AlertEngine alertEngine = AlertEngine();

  /// True once [ModelHealthMonitor] has switched inference over to
  /// [fallbackEngine] because the primary model hit CRITICAL severity
  /// (spec section 20). The active engine used for every new inference.
  bool get usingFallback => healthMonitor.usingFallback;
  InferenceEngine get activeEngine => usingFallback ? fallbackEngine : engine;

  ReconciliationResult? latestReconciliation;
  DiagnosticResult? latestDiagnosis;
  AlertRecord? latestAlert;
  List<AlertRecord> recentAlerts = [];
  List<InferenceRecord> recentInferences = [];
  int totalInferences = 0;
  bool isBusy = false;

  Future<void> initialize() async {
    await diagnosticEngine.initialize();
    await refreshHealth();
  }

  /// Runs one inference, logs it, then re-evaluates model health.
  /// Alert generation happens synchronously right after, comfortably
  /// inside the <10s (typically <2s) latency budget from spec section 13.
  Future<InferenceRecord> runInference(String input) async {
    final output = activeEngine.run(input);
    final record = toRecord(output, input);
    final id = await telemetryRepo.insert(record);
    final saved = InferenceRecord(
      id: id,
      timestamp: record.timestamp,
      inputHash: record.inputHash,
      prediction: record.prediction,
      confidence: record.confidence,
      modelVersion: record.modelVersion,
    );
    await refreshHealth();
    return saved;
  }

  Future<void> submitFeedback({
    required int inferenceId,
    required FeedbackType type,
    FeedbackCategory category = FeedbackCategory.none,
    String? comment,
  }) async {
    await feedbackService.submit(
      inferenceId: inferenceId,
      type: type,
      category: category,
      comment: comment,
    );
    await refreshHealth();
  }

  /// Re-runs drift detection + reconciliation + diagnosis + alerting.
  /// Called after every inference and every feedback submission so the
  /// dashboard/alerts stay current.
  Future<void> refreshHealth() async {
    isBusy = true;
    notifyListeners();

    totalInferences = await telemetryRepo.count();
    recentInferences = await telemetryRepo.recent(limit: 20);
    final oldestFirst = await telemetryRepo.oldestFirst(limit: 200);
    final drift = driftDetector.analyze(oldestFirst);

    final allFeedback = await feedbackService.all();
    final feedbackSignal = feedbackAnalyzer.analyze(allFeedback);

    final recentAnomaly = drift.hasEnoughData &&
        drift.stdDev > 0 &&
        (drift.baselineConfidence - drift.recentConfidence) > (1.5 * drift.stdDev);

    final reconciliation = reconciliationEngine.reconcile(
      drift: drift,
      feedback: feedbackSignal,
      totalInferences: totalInferences,
      recentAnomalyFlag: recentAnomaly,
    );
    latestReconciliation = reconciliation;
    healthMonitor.evaluate(reconciliation.severity);

    final comments = allFeedback
        .where((f) => f.feedbackType == FeedbackType.incorrect && (f.comment?.isNotEmpty ?? false))
        .toList()
        .reversed
        .take(5)
        .map((f) => f.comment!)
        .toList();

    final diagnosis = await diagnosticEngine.diagnose(reconciliation, feedbackComments: comments);
    latestDiagnosis = diagnosis;

    final alert = await alertEngine.maybeRaiseAlert(reconciliation, diagnosis);
    if (alert != null) latestAlert = alert;
    recentAlerts = await alertEngine.recentAlerts();

    isBusy = false;
    notifyListeners();
  }

  Future<void> resetAll() async {
    await AppDatabase.instance.resetAll();
    healthMonitor.reset();
    latestReconciliation = null;
    latestDiagnosis = null;
    latestAlert = null;
    recentAlerts = [];
    recentInferences = [];
    totalInferences = 0;
    await refreshHealth();
  }
}
