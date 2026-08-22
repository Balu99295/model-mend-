import 'package:flutter/material.dart';

import '../../core/models/health_models.dart';
import '../../core/utils/severity_ui.dart';
import '../../services/app_state.dart';
import '../explain/explain_screen.dart';

class AlertScreen extends StatelessWidget {
  final AppState appState;
  const AlertScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final alerts = appState.recentAlerts;
        return Scaffold(
          appBar: AppBar(title: const Text('Alerts')),
          body: alerts.isEmpty
              ? const Center(child: Text('No degradation alerts yet.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: alerts.length,
                  itemBuilder: (context, i) => _AlertCard(alert: alerts[i]),
                ),
        );
      },
    );
  }
}

class _AlertCard extends StatelessWidget {
  final AlertRecord alert;
  const _AlertCard({required this.alert});

  @override
  Widget build(BuildContext context) {
    final color = severityColor(alert.severity);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(severityIcon(alert.severity), color: color),
                const SizedBox(width: 8),
                Text('MODEL DEGRADATION DETECTED',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 8),
            Text('Severity: ${severityLabel(alert.severity)}', style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Degradation score: ${(alert.degradationScore * 100).toStringAsFixed(0)}%'),
            const SizedBox(height: 8),
            Text('Likely Root Cause: ${rootCauseLabel(alert.rootCause)}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('AI Diagnosis: ${alert.summary}'),
            const SizedBox(height: 4),
            Text('Recommended Action: ${alert.recommendation}'),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ExplainScreen(alert: alert)),
                ),
                icon: const Icon(Icons.psychology_outlined),
                label: const Text('Explain'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
