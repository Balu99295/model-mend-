import 'package:flutter_test/flutter_test.dart';
import 'package:modelmend/core/models/feedback_record.dart';
import 'package:modelmend/core/models/health_models.dart';
import 'package:modelmend/core/models/inference_record.dart';
import 'package:modelmend/data/database/app_database.dart';
import 'package:modelmend/data/repositories/alert_repository.dart';
import 'package:modelmend/data/repositories/feedback_repository.dart';
import 'package:modelmend/data/repositories/telemetry_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await AppDatabase.instance.resetAll();
  });

  group('TelemetryRepository Tests', () {
    final repo = TelemetryRepository();

    test('insert and count inferences correctly', () async {
      expect(await repo.count(), 0);

      final id = await repo.insert(InferenceRecord(
        timestamp: DateTime.now(),
        inputHash: 'hash123',
        prediction: 'churn',
        confidence: 0.94,
        modelVersion: 'v1.0',
      ));
      expect(id, greaterThan(0));
      expect(await repo.count(), 1);
    });

    test('handles 100+ inferences with correct pagination and average confidence', () async {
      for (var i = 0; i < 120; i++) {
        await repo.insert(InferenceRecord(
          timestamp: DateTime.now().subtract(Duration(minutes: 120 - i)),
          inputHash: 'hash-$i',
          prediction: i % 2 == 0 ? 'churn' : 'no_churn',
          confidence: 0.80 + (i % 20) * 0.01,
          modelVersion: 'demo-v1.0',
        ));
      }

      expect(await repo.count(), 120);

      final recent20 = await repo.recent(limit: 20);
      expect(recent20.length, 20);
      // Newest should have highest id
      expect(recent20.first.id, greaterThan(recent20.last.id!));

      final oldest50 = await repo.oldestFirst(limit: 50);
      expect(oldest50.length, 50);
      expect(oldest50.first.id, lessThan(oldest50.last.id!));

      final avg = await repo.averageConfidence();
      expect(avg, inInclusiveRange(0.80, 0.99));
    });
  });

  group('FeedbackRepository Tests', () {
    final telemetryRepo = TelemetryRepository();
    final feedbackRepo = FeedbackRepository();

    test('insert and query feedback records', () async {
      final infId = await telemetryRepo.insert(InferenceRecord(
        timestamp: DateTime.now(),
        inputHash: 'h1',
        prediction: 'churn',
        confidence: 0.91,
        modelVersion: 'v1.0',
      ));

      await feedbackRepo.insert(FeedbackRecord(
        inferenceId: infId,
        timestamp: DateTime.now(),
        feedbackType: FeedbackType.incorrect,
        category: FeedbackCategory.wrongPrediction,
        comment: 'Wrong classification on VIP customer',
      ));

      final all = await feedbackRepo.all();
      expect(all.length, 1);
      expect(all.first.feedbackType, FeedbackType.incorrect);
      expect(all.first.category, FeedbackCategory.wrongPrediction);
      expect(all.first.comment, 'Wrong classification on VIP customer');

      final recent = await feedbackRepo.recent(limit: 10);
      expect(recent.length, 1);
    });
  });

  group('AlertRepository Tests', () {
    final repo = AlertRepository();

    test('insert and retrieve recent alert records', () async {
      await repo.insert(AlertRecord(
        timestamp: DateTime.now(),
        severity: Severity.critical,
        degradationScore: 0.88,
        rootCause: RootCause.inputDataDrift,
        summary: 'Significant drift detected',
        evidence: ['Confidence dropped 30%', 'Negative feedback at 45%'],
        recommendation: 'Switch to fallback model',
      ));

      final recent = await repo.recent(limit: 10);
      expect(recent.length, 1);
      expect(recent.first.severity, Severity.critical);
      expect(recent.first.rootCause, RootCause.inputDataDrift);
      expect(recent.first.evidence.length, 2);
      expect(recent.first.evidence.first, 'Confidence dropped 30%');
    });
  });
}
