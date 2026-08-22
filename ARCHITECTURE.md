# ModelMend — Architecture & Technical Specification

> **Offline-First, On-Device AI Model Health Monitoring & Telemetry Reconciliation Engine**

---

## 1. System Overview & Core Philosophy

**ModelMend** is a mobile-first, offline-capable AI model health monitoring application built with Flutter. It detects AI model degradation on mobile edge devices by reconciling two complementary telemetry streams:
1. **On-Device Inference Telemetry**: Mathematical metrics (confidence scores, moving averages, standard deviation, prediction distribution shifts).
2. **User Feedback Signals**: Qualitative human evaluations (explicit correctness feedback, category classifications, user comments).

By combining these signals on-device using a deterministic reconciliation engine, ModelMend detects silent failures, identifies "confidently wrong" models, generates root-cause diagnoses, executes automatic fallback model switching, and triggers real-time alerts within a sub-second to <10s budget — **entirely offline with zero cloud or backend dependency**.

```mermaid
flowchart TD
    subgraph Input ["1. Inference & Input"]
        RawInput["User / Sensor Input"] --> InfEngine["Active Inference Engine\n(Primary / Fallback)"]
        InfEngine --> InfRecord["Inference Record\n(Hash, Prediction, Confidence)"]
    end

    subgraph Telemetry ["2. Telemetry & Storage"]
        InfRecord --> SQLite[(Local SQLite Database\n'modelmend.db')]
        UserFeedback["User Feedback\n(Correct / Incorrect + Tag)"] --> SQLite
    end

    subgraph Analytics ["3. On-Device Analytics"]
        SQLite --> DriftDet["Statistical Drift Detector\n(Baseline vs Recent Window)"]
        SQLite --> FBAnalyzer["Feedback Analyzer\n(Recent & Overall Rates)"]
    end

    subgraph Core ["4. Signal Reconciliation"]
        DriftDet --> Reconciler["Signal Reconciliation Engine\n- Weights: Drift(40%), FB(30%), Pattern(20%), Anomaly(10%)\n- Agreement vs Conflict Matrix\n- 4-Tier Severity (Healthy/Warning/Degraded/Critical)"]
        FBAnalyzer --> Reconciler
    end

    subgraph Actions ["5. Diagnosis & Health Actions"]
        Reconciler --> DiagEngine["Diagnostic Engine / GenAI Layer\n(Structured Context -> Root Cause & Recommendation)"]
        Reconciler --> HealthMon["Model Health Monitor\n(Hysteresis: Primary ↔ Fallback Switch)"]
        Reconciler --> AlertEng["Alert Engine\n(Latency Budget < 10s)"]
        DiagEngine --> AlertEng
    end

    subgraph UI ["6. Presentation Layer"]
        HealthMon --> Dashboard["Dashboard Screen\n(Health Score, Metrics Grid, Fallback Banner)"]
        AlertEng --> AlertScreen["Alerts Screen"]
        AlertScreen --> ExplainScreen["Explain Screen\n(Evidence-based Root Cause)"]
        SQLite --> InfScreen["Inference Screen"]
        SQLite --> FBScreen["Feedback Screen"]
        SQLite --> DemoScreen["Developer Demo Mode"]
    end
```

---

## 2. Complete Technology Stack

| Layer | Technology | Purpose |
| :--- | :--- | :--- |
| **Framework** | **Flutter SDK (3.x / Material 3)** | Cross-platform mobile (Android, iOS) & Desktop runtime |
| **Language** | **Dart (3.x)** | Type-safe, high-performance compiled logic |
| **Local Database** | **SQLite via `sqflite` / `sqflite_common_ffi`** | Persistent, ACID-compliant on-device storage for inferences, feedback, and alerts |
| **Filesystem / Paths** | **`path` & `path_provider`** | Cross-platform sandboxed local database file resolution |
| **Data Formatting** | **`intl`** | DateTime localization, timestamps, and metric display formatting |
| **Visualizations** | **`fl_chart`** | Interactive mobile charts and degradation trend lines |
| **State Orchestration** | **`ChangeNotifier` (`AppState`)** | Lightweight, reactive app-wide state management without bloated third-party frameworks |
| **Testing Framework** | **`flutter_test` & `sqflite_common_ffi`** | Comprehensive unit testing, widget UI testing, and in-memory database integration tests |

---

## 3. End-to-End Pipeline Architecture

### Step 1: Inference & Telemetry Logging
- Input text or tabular data is hashed with SHA/Hex (`hashInput()`) to safeguard user privacy.
- The active `InferenceEngine` produces an `InferenceOutput` (prediction label, confidence score `0.0-1.0`, model version).
- The transaction is recorded in SQLite table `inferences`.

### Step 2: Statistical Drift Detection (`DriftDetector`)
- Uses rolling windows over inference history:
  - **Baseline Window**: Oldest $N=30$ inferences.
  - **Recent Window**: Newest $N=15$ inferences.
- Computes:
  - $\text{Baseline Confidence } \mu_{\text{base}}$ & $\text{Recent Confidence } \mu_{\text{rec}}$
  - $\text{Confidence Drift \%} = \frac{\mu_{\text{base}} - \mu_{\text{rec}}}{\mu_{\text{base}}} \times 100$
  - $\text{Moving Average}$ & Standard Deviation ($\sigma$)
  - $\text{Prediction Distribution Shift}$: detects $>25\%$ frequency shift in any output class.

### Step 3: Human Feedback Analysis (`FeedbackAnalyzer`)
- Evaluates recent vs total negative feedback rate.
- Tracks feedback categories (`wrongPrediction`, `wrongCategory`, `lowConfidence`, `other`).

### Step 4: Signal Reconciliation Engine (`ReconciliationEngine`)
Reconciles statistical telemetry with human feedback using configured weights:
$$\text{Score} = 0.40 \cdot S_{\text{drift}} + 0.30 \cdot S_{\text{feedback}} + 0.20 \cdot S_{\text{distribution}} + 0.10 \cdot S_{\text{anomaly}}$$

#### Signal Agreement vs. Conflict Matrix
- **AGREE (Both Degraded)**: High drift + high negative feedback $\rightarrow$ Model degraded.
- **AGREE (Both Healthy)**: Low drift + low negative feedback $\rightarrow$ Healthy operation.
- **CONFLICT ("Confidently Wrong")**: High model confidence ($>85\%$) + high negative feedback $\rightarrow$ Critical failure mode where the model fails silently without dropping its internal confidence.
- **CONFLICT ("Early Warning")**: Significant confidence drop + low user feedback $\rightarrow$ Early degradation detected before users notice or report errors.

#### 4-Tier Severity Mapping
- **HEALTHY**: Score $\le 0.30$
- **WARNING**: $0.30 < \text{Score} \le 0.60$
- **DEGRADED**: $0.60 < \text{Score} \le 0.80$
- **CRITICAL**: $\text{Score} > 0.80$

### Step 5: Model Health Monitor & Fallback Activation (`ModelHealthMonitor`)
- Implements hysteresis to avoid rapid flapping:
  - Switches to `FallbackInferenceEngine` when Severity reaches **CRITICAL**.
  - Reverts back to primary model only when health returns to **HEALTHY**.
- Displays real-time status banner on the Dashboard: `"Primary model degraded. Fallback model activated."`

### Step 6: Diagnostic Engine & GenAI Layer (`DiagnosticEngine`)
- Prepares structured `DiagnosticContext` containing statistical evidence and feedback.
- Routes through `GenAIService`:
  - Primary: `LocalLLMProvider` (on-device LLM runtime).
  - Fallback: `FallbackDiagnosticProvider` (deterministic rule-based diagnostic engine reasoning solely from structured evidence).
- Identifies Root Cause:
  1. `inputDataDrift`
  2. `modelConfidenceDegradation`
  3. `predictionDistributionShift`
  4. `possibleModelPipelineIssue`
  5. `userFeedbackAnomaly`
  6. `insufficientEvidence`

### Step 7: Alert Engine (`AlertEngine`)
- Triggers an alert when degradation score meets or exceeds `Thresholds.alertTriggerScore` ($0.60$ / WARNING+).
- Persists to SQLite `alerts` table.
- Latency is strictly bounded ($<10\text{s}$, typically $<500\text{ms}$).

---

## 4. Local Database Schema

```sql
-- Inferences Table
CREATE TABLE inferences (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  timestamp TEXT NOT NULL,
  input_hash TEXT NOT NULL,
  prediction TEXT NOT NULL,
  confidence REAL NOT NULL,
  model_version TEXT NOT NULL
);
CREATE INDEX idx_inf_timestamp ON inferences(timestamp);

-- User Feedback Table
CREATE TABLE feedback (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  inference_id INTEGER NOT NULL,
  timestamp TEXT NOT NULL,
  feedback_type TEXT NOT NULL, -- 'correct' | 'incorrect'
  category TEXT,               -- 'wrongPrediction' | 'wrongCategory' | 'lowConfidence' | 'other' | 'none'
  comment TEXT,
  FOREIGN KEY(inference_id) REFERENCES inferences(id)
);
CREATE INDEX idx_fb_timestamp ON feedback(timestamp);

-- Alerts Table
CREATE TABLE alerts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  timestamp TEXT NOT NULL,
  severity TEXT NOT NULL,       -- 'healthy' | 'warning' | 'degraded' | 'critical'
  degradation_score REAL NOT NULL,
  root_cause TEXT NOT NULL,
  summary TEXT NOT NULL,
  evidence TEXT NOT NULL,       -- Pipe-delimited '|||' string list
  recommendation TEXT NOT NULL
);
CREATE INDEX idx_alert_timestamp ON alerts(timestamp);
```

---

## 5. UI Screen Structure & Navigation

The user interface follows a 5-tab Material 3 bottom navigation shell with deep-linking to diagnostic explanations:

1. **Dashboard (`DashboardScreen`)**
   - Health status card with dynamic severity color and icon.
   - Fallback model activation banner.
   - 2x3 metrics grid (Total inferences, average confidence, recent confidence, confidence drift, negative feedback rate, active model version).
   - Recent alerts preview.
2. **Inference (`InferenceScreen`)**
   - Interactive prediction runner with instant confidence score and quick feedback thumbs (Up/Down).
3. **Feedback (`FeedbackScreen`)**
   - Multi-step feedback reporting for recent inferences with category chips and optional comments.
4. **Alerts (`AlertScreen`)**
   - List of all raised model health alerts with severity badges, AI summary, and recommendation.
   - "Explain" button on each alert navigating to `ExplainScreen`.
5. **Explain (`ExplainScreen`)**
   - Step-by-step numbered evidence cards explaining exactly why the alert fired.
   - Likely root-cause display with actionable operational recommendations.
6. **Developer Demo Mode (`DemoModeScreen`)**
   - Instant traffic generators for live demos:
     - `Generate Normal Traffic` (20 high-confidence inferences).
     - `Simulate Model Degradation` (20 low-confidence inferences).
     - `Generate Negative Feedback` (attaches negative ratings).
     - `Reset Model Health` (clears database and resets monitor).

---

## 6. Reliability, Safety & Edge Constraints

- **100% Offline**: Zero HTTP/REST calls, no third-party telemetry servers, zero external network requirements.
- **Privacy First**: Raw input text is never persisted directly in clear text; only hashed representations are stored.
- **Fail-Safe Fallbacks**: If any on-device ML model or LLM throws an error or malformed response, the system falls back seamlessly to deterministic math-based and rule-based providers without crashing.
- **Strict Latency Budget**: Critical health checks and alerting execute synchronously in under 2 seconds.
