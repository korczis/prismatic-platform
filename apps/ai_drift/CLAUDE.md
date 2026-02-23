# CLAUDE.md - AI Drift Calibrated Decision Layer

| **Field** | **Value** |
|-----------|-----------|
| **Version** | 0.1.0 |
| **Status** | Production Ready |
| **Domain** | Calibrated Drift Detection |
| **Architecture** | 5-Layer Pipeline, Pure Functional Core |
| **Quality Level** | Zero Compromise |

---

## Quick Navigation

| Document | Description |
|----------|-------------|
| [Platform CLAUDE.md](../../CLAUDE.md) | Main platform documentation |
| [Prismatic Algorithms](../prismatic_algorithms/CLAUDE.md) | Upstream algorithm library |
| [AI Evo Monitor](../app_ai_evo_monitor/CLAUDE.md) | Drift detection primitives |

---

## Overview

`ai_drift` provides a 5-layer calibrated decision pipeline for statistically rigorous drift detection. Every threshold is derived from a cost model — no hardcoded magic constants.

### Design Principles

- **No Magic Constants**: Every threshold derived from `cost_fp / (cost_fp + cost_fn)`
- **Compose, Don't Reimplement**: All algorithms delegate to `prismatic_algorithms` and `app_ai_evo_monitor`
- **Stateless Core**: `(reference, observed, policy, calibration_params) -> Decision`
- **Invariant Gates**: Post-condition checks catch bugs like "always-true" detection
- **Artifact Stamping**: Every decision carries commit SHA, config hash, policy version

---

## Architecture: 5-Layer Pipeline

```
L1: Detection   -> raw ensemble scores (KS, PSI)
L2: Calibration -> Platt/isotonic -> P(drift) in [0,1]
L3: Uncertainty -> bootstrap CI + threshold stability
L4: Policy      -> cost(FP)/cost(FN) -> derived threshold
L5: Monitoring  -> rolling PSI on own calibration distribution
```

### Module Map

| Module | Layer | Purpose |
|--------|-------|---------|
| `AiDrift` | Facade | Public API |
| `AiDrift.Pipeline` | All | 5-layer with-chain composition |
| `AiDrift.Ensemble` | L1 | Multi-test orchestrator |
| `AiDrift.Ensemble.TestAdapter` | L1 | Behaviour for test adapters |
| `AiDrift.Ensemble.KsAdapter` | L1 | KS test via DriftDetector |
| `AiDrift.Ensemble.PsiAdapter` | L1 | PSI via Drift module |
| `AiDrift.Calibrator` | L2 | Calibration orchestrator |
| `AiDrift.Calibrator.Params` | L2 | Learned parameter struct |
| `AiDrift.Calibrator.PlattAdapter` | L2 | Platt scaling adapter |
| `AiDrift.Calibrator.IsotonicAdapter` | L2 | Isotonic regression adapter |
| `AiDrift.Uncertainty` | L3 | Bootstrap CI + stability |
| `AiDrift.Policy` | L4 | Versioned policy with cost model |
| `AiDrift.CostModel` | L4 | Bayes decision rule |
| `AiDrift.CalibrationMonitor` | L5 | Self-monitoring via rolling PSI |
| `AiDrift.Decision` | Cross | Result struct |
| `AiDrift.Artifact` | Cross | Forensic stamping |
| `AiDrift.InvariantGates` | Cross | Post-condition validation |
| `AiDrift.GoldenDataset` | Cross | Regression test cases |
| `AiDrift.Types` | Cross | Shared type definitions |

---

## Usage

```elixir
# 1. Define policy (cost model drives threshold)
{:ok, policy} = AiDrift.Policy.new(%{
  version: "1.0.0",
  cost_fp: 10.0,
  cost_fn: 100.0,
  profile: :balanced,
  tests: [:ks, :psi],
  calibration_method: :platt
})

# 2. Train calibration from labeled data
{:ok, cal_params} = AiDrift.train_calibration(
  training_scores, training_labels, :platt
)

# 3. Detect drift (full pipeline)
{:ok, decision} = AiDrift.detect(reference, observed, policy, cal_params)

decision.detected     # => true/false
decision.probability  # => 0.73 (calibrated P(drift))
decision.threshold    # => 0.5 (derived from cost model)
decision.gates_passed # => true

# 4. Fast detection (no uncertainty/monitoring)
{:ok, decision} = AiDrift.detect_fast(reference, observed, policy, cal_params)

# 5. Batch validation
{:ok, :all_passed} = AiDrift.validate_batch(decisions)
```

---

## Dependencies

| Dependency | Purpose |
|------------|---------|
| `prismatic_algorithms` | Calibration, drift, uncertainty, integrity algorithms |
| `app_ai_evo_monitor` | KSWIN/ADWIN/Page-Hinkley drift detection |
| `jason` | JSON encoding for artifact hashing |
| `stream_data` | Property-based testing (test only) |

---

## Testing

```bash
cd apps/ai_drift
mix test                    # All tests
mix test --only property    # Property-based tests only
mix compile --warnings-as-errors  # Zero warnings
```

---

**Compliance**: [No Mercy No Doubts](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)
