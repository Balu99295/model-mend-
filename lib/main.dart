import 'package:flutter/material.dart';

import 'features/alerts/alert_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/demo/demo_mode_screen.dart';
import 'features/feedback/feedback_screen.dart';
import 'features/inference/inference_screen.dart';
import 'services/app_state.dart';

void main() {
  runApp(const ModelMendApp());
}

class ModelMendApp extends StatefulWidget {
  const ModelMendApp({super.key});

  @override
  State<ModelMendApp> createState() => _ModelMendAppState();
}

class _ModelMendAppState extends State<ModelMendApp> {
  final AppState appState = AppState();
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    appState.initialize().then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ModelMend',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF3949AB),
        useMaterial3: true,
      ),
      home: _ready ? RootShell(appState: appState) : const _SplashScreen(),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.health_and_safety_outlined, size: 48),
            SizedBox(height: 12),
            Text('ModelMend'),
            SizedBox(height: 16),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

/// Bottom-nav shell wiring the priority order from spec section 25:
/// Dashboard, Inference, Feedback, Alert, Explain (reached from Alert),
/// Developer Demo Mode.
class RootShell extends StatefulWidget {
  final AppState appState;
  const RootShell({super.key, required this.appState});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardScreen(appState: widget.appState),
      InferenceScreen(appState: widget.appState),
      FeedbackScreen(appState: widget.appState),
      AlertScreen(appState: widget.appState),
      DemoModeScreen(appState: widget.appState),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.play_circle_outline), label: 'Inference'),
          NavigationDestination(icon: Icon(Icons.feedback_outlined), label: 'Feedback'),
          NavigationDestination(icon: Icon(Icons.notifications_active_outlined), label: 'Alerts'),
          NavigationDestination(icon: Icon(Icons.science_outlined), label: 'Demo'),
        ],
      ),
    );
  }
}
