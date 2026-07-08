# AI Drift — Sledování driftu AI modelů (`ai_drift`)

## 🇨🇿 Manažerské shrnutí

Tato aplikace implementuje statistické sledování driftu AI/ML systémů napříč Prismatic Platform. AI model drift je jev, kdy LLM provider (Claude, OpenAI, Ollama) nebo trained ML model postupně mění své chování — distribuce výstupů se posouvá, kvalita kalibrace klesá, response latencies driftují. Bez systematického monitoringu by tyto změny prošly bez povšimnutí, dokud by nezačaly degradovat downstream systémy.

V praxi `ai_drift` poskytuje 5-vrstvý kalibrovaný rozhodovací pipeline (Detection → Calibration → Uncertainty → Policy → Monitoring) s rigorózními statistickými testy (KS, PSI, ensemble), HR decision monitoringem s detekcí biasu a fairness analýzou, a golden dataset managementem pro validaci modelů. Rozhoduje na základě cost modelu — žádné magic constants, vše derivováno z `cost_fp / (cost_fp + cost_fn)`.

## Abstract

AI Drift is a statistical drift detection and monitoring engine for AI/ML systems within the Prismatic Platform. It provides ensemble-based distribution drift detection, HR decision monitoring with bias detection and fairness analysis, and golden dataset management for model validation. The application implements multiple statistical tests (KS, PSI, ensemble) to identify when AI model behavior deviates from established baselines, enabling proactive intervention before degraded performance impacts production systems.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

AI models deployed in production environments experience **concept drift** and **data drift** over time as underlying data distributions shift. Without continuous monitoring, model predictions degrade silently, leading to incorrect decisions. In regulated domains like HR, unchecked drift can introduce discriminatory bias. AI Drift addresses this through:

- **Statistical Distribution Monitoring**: Detecting shifts in input feature and output prediction distributions
- **Ensemble Detection**: Combining multiple statistical tests for robust drift identification
- **Fairness-Aware Monitoring**: Ensuring AI-driven HR decisions maintain equity across protected groups

### 1.2 Algorithmic Approach

- **Kolmogorov-Smirnov Test**: Non-parametric test measuring maximum distance between cumulative distribution functions
- **Population Stability Index (PSI)**: Quantifies distribution shift between reference and current populations
- **Ensemble Aggregation**: Combines KS, PSI, and custom adapters for multi-signal drift verdicts
- **Bias Detection**: Statistical tests across demographic groups for disparate impact analysis
- **Compliance Checking**: Automated regulatory compliance verification for AI decisions

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[AI Drift Facade] --> B[Ensemble Engine]
    A --> C[HR Decision Monitor]
    A --> D[Golden Dataset Manager]
    B --> E[KS Adapter]
    B --> F[PSI Adapter]
    B --> G[Test Adapter]
    C --> H[Bias Detector]
    C --> I[Fairness Analyzer]
    C --> J[Compliance Checker]
    C --> K[Audit Trail]
    D --> L[Enterprise Compliance Engine]
```

### 2.2 Supervision Tree

The application runs under the platform's supervision with dedicated GenServers for ensemble management and HR monitoring pipelines.

### 2.3 Data Flow

1. Model predictions and input features flow into the Ensemble Engine
2. Multiple statistical adapters (KS, PSI) independently assess drift
3. Ensemble aggregation produces a unified drift verdict with confidence
4. HR Decision Monitor applies bias detection and fairness analysis
5. Compliance Checker validates against regulatory requirements
6. Audit Trail records all decisions for post-hoc review

---

## 3. Implementation Details

### 3.1 Key Modules

- `AiDrift`: Main facade module providing the public API
- `AiDrift.Ensemble.KsAdapter`: Kolmogorov-Smirnov statistical test implementation
- `AiDrift.Ensemble.PsiAdapter`: Population Stability Index calculation
- `AiDrift.HrDecisionMonitor`: Monitors AI-driven HR decisions for bias
- `AiDrift.HrDecisionMonitor.BiasDetector`: Detects statistical bias across protected groups
- `AiDrift.HrDecisionMonitor.FairnessAnalyzer`: Analyzes fairness metrics (disparate impact, equal opportunity)
- `AiDrift.HrDecisionMonitor.ComplianceChecker`: Regulatory compliance verification
- `AiDrift.HrDecisionMonitor.AuditTrail`: Immutable audit log for all HR decisions
- `AiDrift.GoldenDataset`: Reference dataset management for drift baselines
- `AiDrift.Enterprise.ComplianceEngine`: Enterprise-grade compliance orchestration

### 3.2 State Management

- **Golden Datasets**: Stored as versioned reference distributions for baseline comparison
- **Drift History**: Time-series of drift scores maintained for trend analysis
- **Audit Trail**: Immutable append-only log of all monitored decisions

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec detect_drift(reference :: list(), current :: list(), opts :: keyword()) :: {:ok, drift_result()} | {:error, reason()}
@spec monitor_hr_decision(decision :: map()) :: {:ok, monitoring_result()} | {:error, reason()}
@spec check_fairness(decisions :: list(), opts :: keyword()) :: {:ok, fairness_report()} | {:error, reason()}
```

### 4.2 Events & Messages

- `[:ai_drift, :drift, :detected]` - Drift threshold exceeded
- `[:ai_drift, :hr, :decision_monitored]` - HR decision processed
- `[:ai_drift, :bias, :detected]` - Bias threshold exceeded

---

## 5. Platform Integration

- **[Prismatic Algorithms](../prismatic_algorithms/README.md)**: Statistical algorithm implementations
- **[App AI Evo Monitor](../app_ai_evo_monitor/README.md)**: AI evolution monitoring integration
- **[Prismatic Academy](/academy)**: Learning paths for drift detection and fairness analysis
- **[Prismatic API](/api)**: Auto-discovered REST endpoints at `/api/v1/ai_drift/*`

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:ai_drift, in_umbrella: true}
```

### 6.2 Configuration

```elixir
config :ai_drift,
  drift_threshold: 0.05,
  ensemble_adapters: [:ks, :psi],
  fairness_threshold: 0.8
```

### 6.3 Examples

```elixir
# Detect distribution drift
reference = [1.0, 2.0, 3.0, 4.0, 5.0]
current = [1.5, 2.5, 3.5, 4.5, 5.5]
{:ok, result} = AiDrift.detect_drift(reference, current)

# Monitor an HR decision
decision = %{type: :hiring, candidate_id: "C123", score: 0.85, demographics: %{}}
{:ok, monitoring} = AiDrift.monitor_hr_decision(decision)
```

---

## 7. References

- [Kolmogorov-Smirnov Test](https://en.wikipedia.org/wiki/Kolmogorov%E2%80%93Smirnov_test)
- [Population Stability Index](https://scholarworks.wmich.edu/dissertations/3208/)
- [AI Fairness 360](https://aif360.mybluemix.net/)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`app_ai_evo_monitor`](../app_ai_evo_monitor/README.md)
- [`prismatic_algorithms`](../prismatic_algorithms/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_web`](../prismatic_web/README.md)

### Sibling Apps — AI Safety & Alignment

- [`prismatic_ai_alignment_core`](../prismatic_ai_alignment_core/README.md)
- [`ai_compliance_audit`](../ai_compliance_audit/README.md)
- `ai_drift` _(this app)_
- [`app_ai_evo_monitor`](../app_ai_evo_monitor/README.md)
- [`app_ai_interpretability`](../app_ai_interpretability/README.md)
- [`app_ai_metacognitive`](../app_ai_metacognitive/README.md)
- [`app_ai_safety`](../app_ai_safety/README.md)
- [`app_ai_transparency`](../app_ai_transparency/README.md)
- [`app_ai_value_align`](../app_ai_value_align/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `AiDrift`
- `AiDrift.Application`
- `AiDrift.Artifact`
- `AiDrift.CalibrationMonitor`
- `AiDrift.Calibrator`
- `AiDrift.Calibrator.IsotonicAdapter`
- `AiDrift.Calibrator.Params`
- `AiDrift.Calibrator.PlattAdapter`
- `AiDrift.CostModel`
- `AiDrift.Decision`
- `AiDrift.Ensemble`
- `AiDrift.Ensemble.KsAdapter`
- `AiDrift.Ensemble.PsiAdapter`
- `AiDrift.Ensemble.TestAdapter`
- `AiDrift.Enterprise`
- `AiDrift.Enterprise.AuditLog`
- `AiDrift.Enterprise.AuditTrail`
- `AiDrift.Enterprise.ComplianceEngine`
- `AiDrift.Enterprise.CostModel`
- `AiDrift.Enterprise.CostModelEngine`
- `AiDrift.Enterprise.Deployment`
- `AiDrift.Enterprise.GovernanceWorkflow`
- `AiDrift.Enterprise.Policy`
- `AiDrift.Enterprise.PolicyVersion`
- `AiDrift.Enterprise.PrivacyIntegration`
- `AiDrift.Enterprise.RegulatoryConstraints`
- `AiDrift.Enterprise.ReportingFramework`
- `AiDrift.GoldenDataset`
- `AiDrift.HrDecisionMonitor`
- `AiDrift.HrDecisionMonitor.AuditTrail`
- `AiDrift.HrDecisionMonitor.BiasDetector`
- `AiDrift.HrDecisionMonitor.ComplianceChecker`
- `AiDrift.HrDecisionMonitor.FairnessAnalyzer`
- `AiDrift.InvariantGates`
- `AiDrift.Optimization`
- `AiDrift.Pipeline`
- `AiDrift.Policy`
- `AiDrift.Production`
- `AiDrift.Production.ABTestingFramework`
- `AiDrift.Production.ConfigurationManager`
- `AiDrift.Production.IntegrationManager`
- `AiDrift.Production.MonitoringDashboard`
- `AiDrift.Production.PerformanceOptimizer`
- `AiDrift.Repo`
- `AiDrift.Schemas.Calibration`
- `AiDrift.Schemas.Decision`
- `AiDrift.Schemas.Monitoring`
- `AiDrift.Schemas.Policy`
- `AiDrift.Types`
- `AiDrift.Uncertainty`
- `AuditRecord`
<!-- /RDME:MODULE-INDEX -->
