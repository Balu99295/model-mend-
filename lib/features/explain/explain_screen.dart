import 'package:flutter/material.dart';

import '../../core/models/health_models.dart';
import '../../core/utils/severity_ui.dart';

/// Shows concise, evidence-based reasoning only — never a raw model
/// chain-of-thought, per spec section 18.
class ExplainScreen extends StatelessWidget {
  final AlertRecord alert;
  const ExplainScreen({super.key, required this.alert});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Why was this alert generated?')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (var i = 0; i < alert.evidence.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(radius: 12, child: Text('${i + 1}', style: const TextStyle(fontSize: 12))),
                  const SizedBox(width: 12),
                  Expanded(child: Text(alert.evidence[i])),
                ],
              ),
            ),
          const Divider(height: 32),
          Text('Likely Cause', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(rootCauseLabel(alert.rootCause), style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Text('Recommendation', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(alert.recommendation),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(severityIcon(alert.severity), color: severityColor(alert.severity)),
              const SizedBox(width: 8),
              Text('Severity: ${severityLabel(alert.severity)}'),
            ],
          ),
        ],
      ),
    );
  }
}
