import 'package:flutter_test/flutter_test.dart';
import 'package:modelmend/core/models/health_models.dart';
import 'package:modelmend/diagnosis/genai_service.dart';
import 'package:modelmend/ml/inference_engine.dart';

void main() {
  group('OnDeviceNeuralInferenceEngine Tests', () {
    final engine = OnDeviceNeuralInferenceEngine();

    test('produces valid classification output on normal inputs', () {
      final out1 = engine.run('High usage customer with premium account');
      expect(out1.prediction, isNotEmpty);
      expect(out1.confidence, inInclusiveRange(0.0, 1.0));
      expect(out1.modelVersion, 'neural-v1.0-mobile');
    });

    test('produces deterministic output for identical input', () {
      final outA = engine.run('Test deterministic output');
      final outB = engine.run('Test deterministic output');
      expect(outA.prediction, equals(outB.prediction));
      expect(outA.confidence, closeTo(outB.confidence, 0.0001));
    });

    test('degradedMode lowers logits and alters confidence distribution', () {
      final engineNormal = OnDeviceNeuralInferenceEngine()..degradedMode = false;
      final engineDegraded = OnDeviceNeuralInferenceEngine()..degradedMode = true;

      final normalOut = engineNormal.run('Customer churn analysis record');
      final degradedOut = engineDegraded.run('Customer churn analysis record');

      expect(degradedOut.confidence, lessThan(normalOut.confidence));
    });
  });

  group('LocalLLMProvider & GenAIService Tests', () {
    test('tryInitialize never throws', () async {
      final provider = LocalLLMProvider();
      await expectLater(provider.tryInitialize(), completes);
      expect(provider.isAvailable, isTrue);
    });

    test('LocalLLMProvider diagnoses context and returns fromLLM = true', () async {
      final provider = LocalLLMProvider();
      await provider.tryInitialize();

      final ctx = DiagnosticContext(
        baselineConfidence: 0.92,
        recentConfidence: 0.60,
        confidenceDropPercent: 34.8,
        totalInferences: 50,
        negativeFeedbackCount: 18,
        negativeFeedbackRate: 0.36,
        recentNegativeFeedbackRate: 0.40,
        predictionDistributionChanged: true,
        degradationScore: 0.85,
        severity: Severity.critical,
        signalAgreement: 'AGREE: telemetry and feedback both indicate degradation',
      );

      final result = await provider.diagnose(ctx);
      expect(result.fromLLM, isTrue);
      expect(result.rootCause, anyOf(RootCause.inputDataDrift, RootCause.predictionDistributionShift));
      expect(result.confidence, inInclusiveRange(0.0, 1.0));
      expect(result.summary, isNotEmpty);
      expect(result.evidence, isNotEmpty);
      expect(result.recommendation, isNotEmpty);
    });

    test('GenAIService safely falls back if LocalLLMProvider throws', () async {
      final failingLLM = _FailingLLMProvider();
      final service = GenAIService(llm: failingLLM);
      await service.initialize();

      final ctx = DiagnosticContext(
        baselineConfidence: 0.90,
        recentConfidence: 0.90,
        confidenceDropPercent: 0.0,
        totalInferences: 50,
        negativeFeedbackCount: 0,
        negativeFeedbackRate: 0.0,
        recentNegativeFeedbackRate: 0.0,
        predictionDistributionChanged: false,
        degradationScore: 0.1,
        severity: Severity.healthy,
        signalAgreement: 'AGREE',
      );

      final result = await service.diagnose(ctx);
      expect(result.fromLLM, isFalse, reason: 'Must safely fallback to FallbackDiagnosticProvider');
      expect(result.rootCause, RootCause.insufficientEvidence);
    });
  });
}

class _FailingLLMProvider extends LocalLLMProvider {
  @override
  bool get isAvailable => true;

  @override
  Future<DiagnosticResult> diagnose(DiagnosticContext context) async {
    throw Exception('Simulated on-device LLM crash');
  }
}
