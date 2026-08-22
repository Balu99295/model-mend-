import '../core/models/health_models.dart';
import 'genai_service.dart';

/// Thin orchestration layer between ReconciliationEngine output and
/// GenAIService. Kept separate so alert/UI code depends on this stable
/// interface, not on GenAI internals.
class DiagnosticEngine {
  final GenAIService _genAI;

  DiagnosticEngine({GenAIService? genAI}) : _genAI = genAI ?? GenAIService();

  Future<void> initialize() => _genAI.initialize();

  Future<DiagnosticResult> diagnose(
    ReconciliationResult reconciliation, {
    List<String> feedbackComments = const [],
  }) {
    final context = DiagnosticContext.fromReconciliation(reconciliation, comments: feedbackComments);
    return _genAI.diagnose(context);
  }
}
