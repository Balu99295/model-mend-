import 'package:flutter/material.dart';

import '../../core/models/health_models.dart';
import '../../core/utils/severity_ui.dart';
import '../../services/app_state.dart';

class DashboardScreen extends StatelessWidget {
  final AppState appState;
  const DashboardScreen({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final r = appState.latestReconciliation;
        return Scaffold(
          appBar: AppBar(title: const Text('Model Health')),
          body: RefreshIndicator(
            onRefresh: appState.refreshHealth,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _StatusCard(reconciliation: r),
                if (appState.usingFallback) ...[
                  const SizedBox(height: 12),
                  const _FallbackBanner(),
                ],
                const SizedBox(height: 16),
                _MetricsGrid(appState: appState, reconciliation: r),
                const SizedBox(height: 16),
                _RecentAlertsPreview(appState: appState),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatusCard extends StatelessWidget {
  final ReconciliationResult? reconciliation;
  const _StatusCard({required this.reconciliation});

  @override
  Widget build(BuildContext context) {
    final severity = reconciliation?.severity ?? Severity.healthy;
    final color = severityColor(severity);
    final score = reconciliation?.degradationScore ?? 0.0;

    return Card(
      color: color.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(severityIcon(severity), color: color, size: 40),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(severityLabel(severity),
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(color: color, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('Health score: ${(100 - score * 100).toStringAsFixed(0)} / 100'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown when [ModelHealthMonitor] has switched inference over to the
/// fallback model after the primary model hit CRITICAL severity — spec
/// section 20.
class _FallbackBanner extends StatelessWidget {
  const _FallbackBanner();

  @override
  Widget build(BuildContext context) {
    final color = severityColor(Severity.critical);
    return Card(
      color: color.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.swap_horiz, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Primary model degraded. Fallback model activated.',
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricsGrid extends StatelessWidget {
  final AppState appState;
  final ReconciliationResult? reconciliation;
  const _MetricsGrid({required this.appState, required this.reconciliation});

  @override
  Widget build(BuildContext context) {
    final drift = reconciliation?.drift;
    final feedback = reconciliation?.feedback;

    final items = <(String, String)>[
      ('Total Inferences', '${appState.totalInferences}'),
      ('Average Confidence',
          drift != null && drift.hasEnoughData ? '${(drift.movingAverage * 100).toStringAsFixed(0)}%' : '—'),
      ('Recent Confidence',
          drift != null && drift.hasEnoughData ? '${(drift.recentConfidence * 100).toStringAsFixed(0)}%' : '—'),
      ('Confidence Drift',
          drift != null && drift.hasEnoughData ? '${drift.confidenceDriftPercent.toStringAsFixed(1)}%' : '—'),
      ('Negative Feedback Rate',
          feedback != null ? '${(feedback.recentNegativeFeedbackRate * 100).toStringAsFixed(0)}%' : '—'),
      ('Model Version', appState.activeEngine.modelVersion),
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.6,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      children: items
          .map((e) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(e.$1, style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 6),
                      Text(e.$2, style: Theme.of(context).textTheme.titleLarge),
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }
}

class _RecentAlertsPreview extends StatelessWidget {
  final AppState appState;
  const _RecentAlertsPreview({required this.appState});

  @override
  Widget build(BuildContext context) {
    final alerts = appState.recentAlerts.take(3).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Recent Alerts', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (alerts.isEmpty) const Text('No alerts yet.'),
            for (final a in alerts)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(severityIcon(a.severity), color: severityColor(a.severity)),
                title: Text(severityLabel(a.severity)),
                subtitle: Text(a.summary, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
          ],
        ),
      ),
    );
  }
}
