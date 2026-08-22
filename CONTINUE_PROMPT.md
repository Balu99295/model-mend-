You are continuing an existing hackathon MVP called **ModelMend** — an
offline-first Flutter app that detects AI model degradation by reconciling
on-device inference telemetry with user feedback, then produces a root-cause
diagnosis, alert, and (when critical) switches to a fallback model.

I'm attaching the current codebase (Dart/Flutter source in `lib/`, unit
tests in `test/`, `pubspec.yaml`, `setup.sh`, `README.md`). It is
source-complete for the core pipeline **and** the bonus fallback-model
switch, but has **never been compiled** (written in a sandbox with no
Flutter SDK). Do not restart the design — extend and fix what's there.

## Already built (do not redesign)
- SQLite-backed telemetry/feedback/alert storage (`data/database`,
  `data/repositories`)
- Deterministic demo inference engine + a second, more conservative
  fallback engine, both behind the same `InferenceEngine` interface
  (`ml/inference_engine.dart`)
- Statistical drift detector: baseline vs recent confidence, std dev,
  prediction-distribution shift (`ml/drift_detector.dart`)
- Feedback analyzer: overall + recent negative feedback rate
  (`feedback/feedback_analyzer.dart`)
- Signal reconciliation engine that explicitly handles agreement vs conflict
  between telemetry and feedback signals, weighted degradation score, 4-tier
  severity (`diagnosis/reconciliation_engine.dart`)
- `GenAIService` abstraction with a stub `LocalLLMProvider` and a fully
  working deterministic `FallbackDiagnosticProvider` that reasons only from
  structured evidence (`diagnosis/genai_service.dart`)
- Alert engine that persists + surfaces alerts within the <10s latency
  budget (`alerts/alert_engine.dart`)
- `ModelHealthMonitor` that watches reconciled severity and switches
  `AppState.activeEngine` from primary to fallback at CRITICAL, back to
  primary only once fully HEALTHY again (`ml/health_monitor.dart`), with a
  "Primary model degraded. Fallback model activated." banner on the
  Dashboard
- `AppState` orchestrator wiring the whole pipeline for the UI
  (`services/app_state.dart`)
- Screens: Dashboard, Inference, Feedback, Alerts, Explain, Developer Demo
  Mode (synthetic normal/degraded traffic + negative feedback + reset)
- Unit tests for `DriftDetector`, `ReconciliationEngine`,
  `FallbackDiagnosticProvider`, and `ModelHealthMonitor` (`test/`)

## Do this first
1. Run `./setup.sh` (or `flutter create --org com.modelmend --project-name
   modelmend .` into a fresh folder, then drop in the provided
   `pubspec.yaml`, `lib/`, and `test/`) to generate platform scaffolding,
   then `flutter pub get`, `flutter analyze`, and `flutter test` — fix
   anything that doesn't compile or fails, since none of this has been
   through a compiler yet.
2. Run it on an emulator/device and walk the demo script in
   `features/demo/demo_mode_screen.dart` end-to-end, including pushing
   severity to CRITICAL to confirm the fallback-model banner appears and
   the Dashboard's "Model Version" tile switches to `fallback-v1.0`. Fix
   anything broken in that flow first since it's the whole point of the
   MVP.

## Then implement, in this priority order
1. **Real on-device LLM for `LocalLLMProvider`** (`diagnosis/genai_service.dart`).
   Pick one lightweight on-device runtime (e.g. MediaPipe LLM Inference /
   Google AI Edge, or a `llama.cpp` FFI plugin with a small quantized gguf
   model bundled as an asset). Implement `tryInitialize()` and `diagnose()`
   to call the model with the exact `DiagnosticContext.toJson()` shape and
   parse back the JSON shape from spec section 12. It must never crash the
   app if the model fails to load or returns malformed JSON — `GenAIService`
   already falls back safely, just don't break that contract. This is
   higher-risk/lower-certainty than everything else here, so budget time
   accordingly and keep the deterministic fallback as the safety net.
2. **Real TFLite/ONNX inference engine** to replace/complement
   `DemoInferenceEngine`, implementing the existing `InferenceEngine`
   interface — no changes needed anywhere else in the pipeline.
3. More unit tests / widget tests as time allows — the existing suite
   covers the scoring/decision logic (`DriftDetector`,
   `ReconciliationEngine`, `FallbackDiagnosticProvider`,
   `ModelHealthMonitor`) but not the repositories or screens.
4. Visual polish only after 1-3 work end-to-end — per the original spec,
   reliability and demoability matter far more than UI polish.

## Constraints to keep respecting
- No backend, everything offline-first, SQLite only.
- Do not introduce microservices, auth, or heavy infra — this is still a
  hackathon MVP.
- Keep every component swappable behind its existing interface
  (`InferenceEngine`, `DiagnosticProvider`) — don't hard-wire a specific
  model implementation into the pipeline classes.
- Alerts must still fire within 10 seconds (ideally <2s) of the triggering
  feedback/inference — don't put anything slow (like an LLM call) on the
  path that *decides whether* to alert; it's fine on the path that explains
  *why*.
