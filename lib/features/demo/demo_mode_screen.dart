import 'package:flutter/material.dart';

import '../../services/app_state.dart';
import '../../services/telemetry_service.dart';

/// Lets judges see the full pipeline react live without needing a real
/// model or real users — spec section 21.
class DemoModeScreen extends StatefulWidget {
  final AppState appState;
  const DemoModeScreen({super.key, required this.appState});

  @override
  State<DemoModeScreen> createState() => _DemoModeScreenState();
}

class _DemoModeScreenState extends State<DemoModeScreen> {
  late final TelemetryService _telemetryService = TelemetryService(widget.appState);
  bool _running = false;
  String? _status;

  Future<void> _run(Future<void> Function() action, String label) async {
    setState(() {
      _running = true;
      _status = 'Running: $label...';
    });
    await action();
    setState(() {
      _running = false;
      _status = 'Done: $label';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Developer Demo Mode')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Generates synthetic traffic through the real pipeline '
            '(inference -> telemetry -> drift -> reconciliation -> diagnosis -> alert) '
            'so the whole workflow can be demoed reliably.',
          ),
          const SizedBox(height: 20),
          _DemoButton(
            icon: Icons.trending_up,
            label: 'Generate Normal Traffic',
            enabled: !_running,
            onPressed: () => _run(() => _telemetryService.generateNormalTraffic(), 'normal traffic'),
          ),
          _DemoButton(
            icon: Icons.trending_down,
            label: 'Simulate Model Degradation',
            enabled: !_running,
            onPressed: () => _run(() => _telemetryService.simulateDegradation(), 'degradation'),
          ),
          _DemoButton(
            icon: Icons.thumb_down_alt_outlined,
            label: 'Generate Negative Feedback',
            enabled: !_running,
            onPressed: () => _run(() => _telemetryService.generateNegativeFeedback(), 'negative feedback'),
          ),
          _DemoButton(
            icon: Icons.restart_alt,
            label: 'Reset Model Health',
            enabled: !_running,
            destructive: true,
            onPressed: () => _run(() => _telemetryService.resetModelHealth(), 'reset'),
          ),
          const SizedBox(height: 20),
          if (_running) const LinearProgressIndicator(),
          if (_status != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_status!)),
          const SizedBox(height: 24),
          Text('Suggested demo script:', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          const Text(
            '1. Generate Normal Traffic -> Dashboard shows HEALTHY (~92% confidence)\n'
            '2. Simulate Model Degradation -> generates low-confidence predictions\n'
            '3. Generate Negative Feedback -> attaches negative feedback to recent predictions\n'
            '4. Open Dashboard -> should show DEGRADED / CRITICAL\n'
            '5. Open Alerts -> tap Explain to see evidence + root cause',
          ),
        ],
      ),
    );
  }
}

class _DemoButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool enabled;
  final bool destructive;
  final VoidCallback onPressed;

  const _DemoButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onPressed,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        width: double.infinity,
        child: destructive
            ? OutlinedButton.icon(
                onPressed: enabled ? onPressed : null,
                icon: Icon(icon, color: Colors.red),
                label: Text(label, style: const TextStyle(color: Colors.red)),
              )
            : FilledButton.icon(
                onPressed: enabled ? onPressed : null,
                icon: Icon(icon),
                label: Text(label),
              ),
      ),
    );
  }
}
