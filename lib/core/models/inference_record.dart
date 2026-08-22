class InferenceRecord {
  final int? id;
  final DateTime timestamp;
  final String inputHash;
  final String prediction;
  final double confidence;
  final String modelVersion;

  InferenceRecord({
    this.id,
    required this.timestamp,
    required this.inputHash,
    required this.prediction,
    required this.confidence,
    required this.modelVersion,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'input_hash': inputHash,
        'prediction': prediction,
        'confidence': confidence,
        'model_version': modelVersion,
      };

  factory InferenceRecord.fromMap(Map<String, dynamic> m) => InferenceRecord(
        id: m['id'] as int?,
        timestamp: DateTime.parse(m['timestamp'] as String),
        inputHash: m['input_hash'] as String,
        prediction: m['prediction'] as String,
        confidence: (m['confidence'] as num).toDouble(),
        modelVersion: m['model_version'] as String,
      );
}
