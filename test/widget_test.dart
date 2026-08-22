import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modelmend/core/models/health_models.dart';
import 'package:modelmend/features/alerts/alert_screen.dart';
import 'package:modelmend/features/dashboard/dashboard_screen.dart';
import 'package:modelmend/features/explain/explain_screen.dart';
import 'package:modelmend/features/inference/inference_screen.dart';
import 'package:modelmend/services/app_state.dart';

void main() {
  group('Widget Tests', () {
    testWidgets('DashboardScreen renders healthy state by default', (WidgetTester tester) async {
      final appState = AppState();
      await tester.pumpWidget(
        MaterialApp(
          home: DashboardScreen(appState: appState),
        ),
      );

      expect(find.text('Model Health'), findsOneWidget);
      expect(find.text('HEALTHY'), findsOneWidget);
      expect(find.text('Total Inferences'), findsOneWidget);
      expect(find.text('Model Version'), findsOneWidget);
      expect(find.text('Primary model degraded. Fallback model activated.'), findsNothing);
    });

    testWidgets('DashboardScreen displays fallback banner when fallback model is active', (WidgetTester tester) async {
      final appState = AppState();
      appState.healthMonitor.evaluate(Severity.critical);

      await tester.pumpWidget(
        MaterialApp(
          home: DashboardScreen(appState: appState),
        ),
      );

      expect(find.text('Primary model degraded. Fallback model activated.'), findsOneWidget);
    });

    testWidgets('AlertScreen renders alert card with severity and root cause', (WidgetTester tester) async {
      final appState = AppState();
      appState.recentAlerts = [
        AlertRecord(
          id: 1,
          timestamp: DateTime.now(),
          severity: Severity.degraded,
          degradationScore: 0.72,
          rootCause: RootCause.inputDataDrift,
          summary: 'Confidence has dropped notably while negative feedback increased.',
          evidence: ['Confidence dropped 24.5% vs baseline.'],
          recommendation: 'Investigate recent input distribution and activate fallback model.',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: AlertScreen(appState: appState),
        ),
      );

      expect(find.text('MODEL DEGRADATION DETECTED'), findsOneWidget);
      expect(find.text('Severity: DEGRADED'), findsOneWidget);
      expect(find.text('Likely Root Cause: Input / Data Drift'), findsOneWidget);
      expect(find.text('Explain'), findsOneWidget);
    });

    testWidgets('ExplainScreen renders numbered evidence list and recommendation', (WidgetTester tester) async {
      final alert = AlertRecord(
        id: 1,
        timestamp: DateTime.now(),
        severity: Severity.critical,
        degradationScore: 0.85,
        rootCause: RootCause.inputDataDrift,
        summary: 'Critical degradation detected across multiple signals.',
        evidence: [
          'Confidence dropped 29.7% vs baseline.',
          'Recent negative feedback rate is 60%.',
          'Recent prediction distribution differs from baseline.',
        ],
        recommendation: 'Activate fallback model immediately and retrain on new data.',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ExplainScreen(alert: alert),
        ),
      );

      expect(find.text('Why was this alert generated?'), findsOneWidget);
      expect(find.text('Confidence dropped 29.7% vs baseline.'), findsOneWidget);
      expect(find.text('Recent negative feedback rate is 60%.'), findsOneWidget);
      expect(find.text('Likely Cause'), findsOneWidget);
      expect(find.text('Input / Data Drift'), findsOneWidget);
      expect(find.text('Activate fallback model immediately and retrain on new data.'), findsOneWidget);
      expect(find.text('Severity: CRITICAL'), findsOneWidget);
    });

    testWidgets('InferenceScreen renders input field and run button', (WidgetTester tester) async {
      final appState = AppState();
      await tester.pumpWidget(
        MaterialApp(
          home: InferenceScreen(appState: appState),
        ),
      );

      expect(find.text('Run Inference'), findsWidgets);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Sample customer record #1'), findsOneWidget);
    });
  });
}
