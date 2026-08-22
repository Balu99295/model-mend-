import '../core/models/health_models.dart';

/// Watches reconciled model health and decides whether the app should be
/// serving predictions from the primary model or a fallback model, per
/// spec section 20 ("Fallback Model — Bonus"):
///
///   Primary Model -> Health Monitor -> Healthy  -> Primary Model
///                                    -> Degraded -> Fallback Model
///
/// Kept deliberately simple for a hackathon build: a single severity
/// threshold with basic hysteresis so it doesn't flap back and forth right
/// at the boundary. `AppState` owns one instance and asks it to `evaluate()`
/// after every `refreshHealth()` pass; it never touches the inference or
/// reconciliation pipeline directly, so it stays swappable/testable on its
/// own (see `test/health_monitor_test.dart`).
class ModelHealthMonitor {
  bool _usingFallback = false;

  bool get usingFallback => _usingFallback;

  /// Switches to the fallback model once severity reaches CRITICAL, and
  /// switches back only once health fully recovers to HEALTHY. Returns the
  /// resulting fallback state.
  bool evaluate(Severity severity) {
    if (!_usingFallback && severity == Severity.critical) {
      _usingFallback = true;
    } else if (_usingFallback && severity == Severity.healthy) {
      _usingFallback = false;
    }
    return _usingFallback;
  }

  void reset() => _usingFallback = false;
}
