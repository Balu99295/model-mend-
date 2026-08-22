# ModelMend — MVP

Offline-first AI model health monitoring app.

```
Inference -> Telemetry (SQLite) -> Drift Detector + Feedback
   -> Reconciliation -> Diagnostic Engine (deterministic fallback,
      Gen-AI-shaped JSON output) -> Health Monitor (primary/fallback
      model switch) -> Alert Engine -> Dashboard / Alert / Explain UI
```

This package ships as **source only** (`lib/`, `test/`, `pubspec.yaml`) —
the sandbox it was written in has no Flutter SDK and no `pub.dev` network
access, so nothing here has ever been run through `flutter analyze` /
`flutter test` / `flutter run`. Do that first, locally, before you rely on
it for a demo.

## 1. Turn this into a runnable Flutter project

Fastest path — run the included script (needs Flutter installed):

```bash
./setup.sh                 # creates ../modelmend_app, copies in lib/+test/,
                            # runs pub get, analyze, and test for you
cd ../modelmend_app
flutter run                 # or: flutter build apk --release
```

Or do it by hand:

```bash
flutter create --org com.modelmend --project-name modelmend modelmend_app
cd modelmend_app
cp ../modelmend/pubspec.yaml .
rm -rf lib test
cp -r ../modelmend/lib .
cp -r ../modelmend/test .
flutter pub get
flutter analyze
flutter test
flutter run   # or: flutter build apk --release
```

`flutter create` generates the `android/`, `ios/`, and platform boilerplate
this package deliberately does not include (no Flutter SDK here to
generate/validate it — hand-writing Gradle/AGP files blind is riskier than
letting the real toolchain generate them correctly).

## 2. What's implemented (source-complete)

Per spec section 27 "Definition of Done":

| # | Item | Status |
|---|------|--------|
| 1-4 | Run inference, log locally, display prediction/confidence | ✅ `ml/inference_engine.dart`, `features/inference/` |
| 5-6 | Confidence drift + feedback rate | ✅ `ml/drift_detector.dart`, `feedback/feedback_analyzer.dart` |
| 7-8 | Reconcile signals, degradation score | ✅ `diagnosis/reconciliation_engine.dart` |
| 9 | Diagnostic summary | ✅ `diagnosis/genai_service.dart` (deterministic `FallbackDiagnosticProvider`, spec-section-12 JSON shape) |
| 10-12 | Alert, root cause, evidence | ✅ `alerts/alert_engine.dart`, `features/alerts/`, `features/explain/` |
| 13 | Offline | ✅ everything is local sqflite, zero network calls |
| 14 | 100+ events | ✅ indexed SQLite table, paged queries (no full-table-in-memory loads) |
| 15 | Alert <10s | ✅ synchronous deterministic path, no network/model load in the hot path |
| 16 | Full workflow demoable | ✅ `features/demo/demo_mode_screen.dart` |
| 17 | Local Gen-AI | ⚠️ abstraction only — `LocalLLMProvider` is a stub (see below); the deterministic provider already satisfies the spec-12 JSON-output contract |
| 18 | Fallback model (primary/secondary switch) | ✅ `ml/health_monitor.dart` (`ModelHealthMonitor`) + `ml/inference_engine.dart` (`FallbackInferenceEngine`), wired into `AppState`, banner on Dashboard |
| 19 | Explain screen | ✅ |
| 20 | Demo degradation simulator | ✅ |

Unit tests (new): `test/drift_detector_test.dart`,
`test/reconciliation_engine_test.dart`,
`test/fallback_diagnostic_provider_test.dart`,
`test/health_monitor_test.dart` — cover the scoring/decision logic most
likely to hide a subtle bug before a demo.

### Fallback model activation (spec section 20) — how it works

- `AppState` now holds both `engine` (primary `DemoInferenceEngine`) and
  `fallbackEngine` (`FallbackInferenceEngine`, a narrower/more conservative
  confidence band) plus a `ModelHealthMonitor`.
- After every `refreshHealth()` pass, the monitor is given the latest
  reconciled `Severity`. It switches to the fallback once severity reaches
  `CRITICAL`, and switches back only once severity fully recovers to
  `HEALTHY` (simple hysteresis so it doesn't flap right at the boundary).
- `AppState.activeEngine` (used by every new `runInference()` call) resolves
  to whichever engine is currently active.
- The Dashboard shows a "Primary model degraded. Fallback model activated."
  banner whenever `appState.usingFallback` is true, and the "Model Version"
  tile reflects whichever engine actually produced the most recent
  predictions.
- To see it in the demo script: run "Simulate Model Degradation" +
  "Generate Negative Feedback" enough times to reach CRITICAL — the banner
  and model version tile will flip live.

## 3. Not yet implemented / left for you

1. **Real on-device LLM** (`lib/diagnosis/genai_service.dart` →
   `LocalLLMProvider`). Still a stub that always reports unavailable, so the
   app always uses the deterministic `FallbackDiagnosticProvider` (fully
   functional and spec-12-compliant, just not a literal LLM call). To wire a
   real one: pick a runtime (e.g. Google AI Edge / MediaPipe LLM Inference,
   or `llama.cpp` via a platform channel/FFI plugin), bundle a small
   quantized model as an asset, implement `tryInitialize()` and `diagnose()`
   in `LocalLLMProvider`, and prompt it to return the exact JSON shape in
   spec section 12. `GenAIService` already routes around failures/timeouts
   safely — no other code needs to change. Given the effort/risk trade-off
   for a hackathon demo, this was intentionally left as a stub rather than
   bundling an unverified binary model asset.
2. **Real TFLite/ONNX model swap-in.** `DemoInferenceEngine` /
   `FallbackInferenceEngine` are deterministic and demo-safe. To go real:
   implement `InferenceEngine` with a `tflite_flutter` (or `onnxruntime`)
   backed class; nothing in telemetry/drift/reconciliation depends on how
   predictions are produced.
3. **Android/iOS platform scaffolding.** Not generated here (no Flutter SDK
   in this sandbox) — run `./setup.sh` (or the manual steps in section 1)
   once, locally, and it's a one-time, ~30-second, always-correct fix.
4. **Not run through `flutter analyze`/`flutter test`.** Do this immediately
   after step 1 — there may be minor null-safety/import nits even though
   the code was written carefully against the Flutter 3.x / Dart 3.x API
   surface.

## 4. Suggested next session prompt

See `CONTINUE_PROMPT.md` in this same folder — paste it into a fresh session
(with this codebase attached) to pick up exactly where this left off.
