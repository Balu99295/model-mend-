import '../core/models/feedback_record.dart';
import 'app_state.dart';

/// Powers the "Developer Demo Mode" buttons: generates synthetic inference
/// and feedback traffic so judges can see the full pipeline react without
/// needing a real model or real users. All generated data flows through the
/// exact same repositories/engines as real usage — no separate demo path.
class TelemetryService {
  final AppState appState;

  TelemetryService(this.appState);

  Future<void> generateNormalTraffic({int count = 20}) async {
    appState.engine.degradedMode = false;
    for (var i = 0; i < count; i++) {
      await appState.runInference('synthetic-input-$i-${DateTime.now().microsecondsSinceEpoch}');
    }
  }

  Future<void> simulateDegradation({int count = 20}) async {
    appState.engine.degradedMode = true;
    for (var i = 0; i < count; i++) {
      await appState.runInference('synthetic-degraded-$i-${DateTime.now().microsecondsSinceEpoch}');
    }
  }

  /// Attaches negative feedback to the most recent inferences.
  Future<void> generateNegativeFeedback({int count = 10}) async {
    final recent = await appState.telemetryRepo.recent(limit: count);
    for (final r in recent) {
      if (r.id == null) continue;
      await appState.feedbackService.submit(
        inferenceId: r.id!,
        type: FeedbackType.incorrect,
        category: FeedbackCategory.wrongPrediction,
        comment: 'Simulated negative feedback for demo.',
      );
    }
    await appState.refreshHealth();
  }

  Future<void> resetModelHealth() async {
    appState.engine.degradedMode = false;
    await appState.resetAll();
  }
}
