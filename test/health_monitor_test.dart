import 'package:flutter_test/flutter_test.dart';
import 'package:modelmend/core/models/health_models.dart';
import 'package:modelmend/ml/health_monitor.dart';
import 'package:modelmend/ml/inference_engine.dart';

void main() {
  group('ModelHealthMonitor', () {
    test('starts on the primary model', () {
      final monitor = ModelHealthMonitor();
      expect(monitor.usingFallback, isFalse);
    });

    test('does not switch for warning/degraded severity, only critical', () {
      final monitor = ModelHealthMonitor();
      monitor.evaluate(Severity.warning);
      expect(monitor.usingFallback, isFalse);
      monitor.evaluate(Severity.degraded);
      expect(monitor.usingFallback, isFalse);
    });

    test('switches to fallback once severity reaches critical', () {
      final monitor = ModelHealthMonitor();
      final switched = monitor.evaluate(Severity.critical);
      expect(switched, isTrue);
      expect(monitor.usingFallback, isTrue);
    });

    test('stays on fallback through warning/degraded (hysteresis) until fully healthy', () {
      final monitor = ModelHealthMonitor();
      monitor.evaluate(Severity.critical);
      monitor.evaluate(Severity.degraded);
      expect(monitor.usingFallback, isTrue, reason: 'should not flap back on partial recovery');
      monitor.evaluate(Severity.healthy);
      expect(monitor.usingFallback, isFalse);
    });

    test('reset() forces the primary model back on', () {
      final monitor = ModelHealthMonitor();
      monitor.evaluate(Severity.critical);
      monitor.reset();
      expect(monitor.usingFallback, isFalse);
    });
  });

  group('FallbackInferenceEngine', () {
    test('reports a distinct model version from the primary demo engine', () {
      final fallback = FallbackInferenceEngine();
      final primary = DemoInferenceEngine();
      expect(fallback.modelVersion, isNot(equals(primary.modelVersion)));
    });

    test('produces confidence within its declared conservative band', () {
      final fallback = FallbackInferenceEngine();
      for (var i = 0; i < 50; i++) {
        final out = fallback.run('input-$i');
        expect(out.confidence, inInclusiveRange(0.80, 0.90));
      }
    });
  });
}
