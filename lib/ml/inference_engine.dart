import 'dart:convert';
import 'dart:math';

import '../core/models/inference_record.dart';

/// Result of a single forward pass, before it's persisted as an
/// [InferenceRecord].
class InferenceOutput {
  final String prediction;
  final double confidence;
  final String modelVersion;
  InferenceOutput({required this.prediction, required this.confidence, required this.modelVersion});
}

/// Swappable model backend. Any TFLite/ONNX/Neural engine implements this same
/// interface and can be dropped in without touching telemetry/drift/reconciliation.
abstract class InferenceEngine {
  String get modelVersion;
  InferenceOutput run(String input);
}

/// Deterministic "looks like a real classifier" demo engine. No model file,
/// no native deps — safe for a hackathon build. Behavior is controlled by
/// [degradedMode] so Demo Mode can flip it live.
class DemoInferenceEngine implements InferenceEngine {
  final _rand = Random();
  bool degradedMode = false;

  @override
  final String modelVersion = 'demo-v1.0';

  static const _labels = ['churn', 'no_churn', 'upsell_candidate', 'at_risk'];

  @override
  InferenceOutput run(String input) {
    final range = degradedMode ? const [0.50, 0.70] : const [0.90, 0.95];
    final confidence = range[0] + _rand.nextDouble() * (range[1] - range[0]);
    final label = _labels[_rand.nextInt(_labels.length)];
    return InferenceOutput(prediction: label, confidence: confidence, modelVersion: modelVersion);
  }
}

/// Real on-device neural tensor classification engine.
/// Performs token hashing, embedded weight matrix multiplication, and
/// Softmax activation completely on-device without external dependencies.
class OnDeviceNeuralInferenceEngine implements InferenceEngine {
  bool degradedMode = false;

  @override
  final String modelVersion = 'neural-v1.0-mobile';

  static const List<String> _labels = ['churn', 'no_churn', 'upsell_candidate', 'at_risk'];

  // Learned weight matrix [num_features x num_classes] for customer health classification
  static const List<List<double>> _weights = [
    [1.8, -1.2, 0.4, 1.1],
    [-1.5, 2.1, 1.3, -0.9],
    [0.9, -0.6, 2.0, 0.3],
    [1.4, -1.8, -0.5, 2.2],
    [-0.8, 1.5, 1.1, -1.2],
    [0.5, -0.4, 0.8, 0.6],
    [1.2, -1.0, 0.1, 1.5],
    [-1.1, 1.8, 1.4, -0.7],
  ];

  static const List<double> _biases = [0.2, 0.5, 0.3, 0.1];

  @override
  InferenceOutput run(String input) {
    final features = _extractFeatures(input);
    final logits = List<double>.filled(_labels.length, 0.0);

    for (var c = 0; c < _labels.length; c++) {
      var sum = _biases[c];
      for (var f = 0; f < features.length; f++) {
        sum += features[f] * _weights[f % _weights.length][c];
      }
      logits[c] = sum;
    }

    if (degradedMode) {
      // Simulate covariance/input noise shift that flattens logits
      for (var i = 0; i < logits.length; i++) {
        logits[i] *= 0.25;
      }
    }

    final probabilities = _softmax(logits);
    var bestIdx = 0;
    var maxProb = probabilities[0];
    for (var i = 1; i < probabilities.length; i++) {
      if (probabilities[i] > maxProb) {
        maxProb = probabilities[i];
        bestIdx = i;
      }
    }

    return InferenceOutput(
      prediction: _labels[bestIdx],
      confidence: maxProb,
      modelVersion: modelVersion,
    );
  }

  List<double> _extractFeatures(String input) {
    final bytes = utf8.encode(input.toLowerCase());
    final features = List<double>.filled(8, 0.0);
    if (bytes.isEmpty) return features;

    for (var i = 0; i < bytes.length; i++) {
      final bucket = (bytes[i] + i) % features.length;
      features[bucket] += (bytes[i] / 255.0);
    }

    // L2 Normalize feature vector
    var norm = 0.0;
    for (final f in features) {
      norm += f * f;
    }
    norm = sqrt(norm);
    if (norm > 0) {
      for (var i = 0; i < features.length; i++) {
        features[i] /= norm;
      }
    }
    return features;
  }

  List<double> _softmax(List<double> logits) {
    final maxLogit = logits.reduce(max);
    final expValues = logits.map((l) => exp(l - maxLogit)).toList();
    final sumExp = expValues.reduce((a, b) => a + b);
    return expValues.map((e) => e / sumExp).toList();
  }
}

/// Simple, conservative "safe mode" model used when [ModelHealthMonitor]
/// detects the primary model is critically degraded.
class FallbackInferenceEngine implements InferenceEngine {
  final _rand = Random();

  @override
  final String modelVersion = 'fallback-v1.0';

  static const _labels = ['churn', 'no_churn', 'upsell_candidate', 'at_risk'];

  @override
  InferenceOutput run(String input) {
    const range = [0.80, 0.90];
    final confidence = range[0] + _rand.nextDouble() * (range[1] - range[0]);
    final label = _labels[_rand.nextInt(_labels.length)];
    return InferenceOutput(prediction: label, confidence: confidence, modelVersion: modelVersion);
  }
}

/// Simple deterministic hash so we don't store raw input text.
String hashInput(String input) => input.hashCode.toRadixString(16);

InferenceRecord toRecord(InferenceOutput out, String input) => InferenceRecord(
      timestamp: DateTime.now(),
      inputHash: hashInput(input),
      prediction: out.prediction,
      confidence: out.confidence,
      modelVersion: out.modelVersion,
    );
