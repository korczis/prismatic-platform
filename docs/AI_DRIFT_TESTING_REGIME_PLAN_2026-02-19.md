# AI Drift Testing Regime Plan

**Version**: 1.0.0
**Date**: 2026-02-19
**Status**: APPROVED - Governance Document
**Classification**: Enterprise Testing Strategy
**Contract**: `detected == (trinity.level == :critical)` (FROZEN)

---

## 1. Executive Summary

This document defines the official three-tier testing regime for the AI Drift Detection Engine. The regime separates concerns into:

| Tier | Name | Purpose | Run Size | Trigger |
|------|------|---------|----------|---------|
| **A** | Engine Correctness Suite | Verify determinism and error-free execution | 1,000 cases | Every PR |
| **B** | Profile Calibration Suite | Validate FPR/TPR targets for config changes | 2,000 cases | Config changes only |
| **C** | Mega Validation | Enterprise-grade release proof | 12,000 cases | Release/default changes |

**Core Principle**: Determinism before metrics. Metrics only gate at appropriate tiers.

**Runtime Contract**: The detection logic `detected == (trinity.level == :critical)` remains frozen. No tier modifies this contract.

---

## 2. Tier A — Engine Correctness Suite

### 2.1 Purpose

Verify that the statistical engine, Trinity logic, evaluator, and async processing produce deterministic, error-free results. This tier does NOT validate metric targets—only correctness.

### 2.2 Specification

| Parameter | Value |
|-----------|-------|
| **Run Size** | 1,000 cases (fixed) |
| **Dataset** | `artifacts/ai_drift_engine_correctness_1000.jsonl` |
| **Seed** | `12345` (pinned) |
| **Timeout** | 10 minutes |
| **Parallelism** | 4 workers |

### 2.3 Trigger Conditions

Run on **every PR** that touches:
- `apps/app_ai_drift/lib/ai_drift/detection/**`
- `apps/app_ai_drift/lib/ai_drift/statistics/**`
- `apps/app_ai_drift/lib/ai_drift/trinity/**`
- `apps/app_ai_drift/lib/ai_drift/qeve_lite/**`
- `apps/app_ai_drift_web/lib/ai_drift_web/controllers/drift_controller.ex`
- `apps/app_ai_drift_web/lib/ai_drift_web/utils/**`

### 2.4 Hard Gates (BLOCKING)

| Gate | Threshold | Description |
|------|-----------|-------------|
| `errors` | `== 0` | No runtime errors during execution |
| `nondeterminism` | `== 0` | Identical inputs produce identical outputs |
| `contradictions` | `== 0` | No logical contradictions in Trinity state |

### 2.5 Soft Metrics (LOGGED, NOT GATING)

| Metric | Logged | Notes |
|--------|--------|-------|
| `FPR` | Yes | False positive rate (informational) |
| `TPR` | Yes | True positive rate (informational) |
| `mean_latency_ms` | Yes | Average response time |
| `p99_latency_ms` | Yes | 99th percentile latency |

### 2.6 Required Artifacts

| Artifact | Path | Retention |
|----------|------|-----------|
| `validation_report.md` | `artifacts/tier_a/validation_report.md` | 14 days |
| `metrics.csv` | `artifacts/tier_a/metrics.csv` | 14 days |
| `run_manifest.json` | `artifacts/tier_a/run_manifest.json` | 14 days |
| `determinism_log.txt` | `artifacts/tier_a/determinism_log.txt` | 14 days |

### 2.7 CI Configuration

```yaml
tier_a_engine_correctness:
  stage: test
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
      changes:
        - apps/app_ai_drift/lib/ai_drift/detection/**
        - apps/app_ai_drift/lib/ai_drift/statistics/**
        - apps/app_ai_drift/lib/ai_drift/trinity/**
        - apps/app_ai_drift/lib/ai_drift/qeve_lite/**
        - apps/app_ai_drift_web/lib/ai_drift_web/controllers/drift_controller.ex
        - apps/app_ai_drift_web/lib/ai_drift_web/utils/**
  script:
    - bash scripts/ai_drift/tier_a_correctness.sh --cases 1000 --seed 12345
  artifacts:
    paths:
      - artifacts/tier_a/
    expire_in: 14 days
  allow_failure: false
```

---

## 3. Tier B — Profile Calibration Suite

### 3.1 Purpose

Validate that a specific profile configuration meets its defined FPR/TPR targets. This tier is triggered only when Trinity configuration or thresholds change.

### 3.2 Specification

| Parameter | Value |
|-----------|-------|
| **Run Size** | 2,000 cases (fixed) |
| **Dataset** | `artifacts/ai_drift_calibration_2000.jsonl` |
| **Seed** | `54321` (pinned) |
| **Timeout** | 20 minutes |
| **Parallelism** | 8 workers |

### 3.3 Trigger Conditions

Run when **any** of these change:
- `config/ai_drift_profiles/*.yaml`
- `apps/app_ai_drift/lib/ai_drift/trinity/trinity_config.ex`
- `apps/app_ai_drift/lib/ai_drift/detection/drift_detector.ex` (threshold constants)
- Any new profile introduction

### 3.4 Hard Gates (BLOCKING)

| Gate | Threshold | Description |
|------|-----------|-------------|
| `errors` | `== 0` | No runtime errors |
| `nondeterminism` | `== 0` | Deterministic execution |
| `contradictions` | `== 0` | No logical contradictions |
| `FPR` | `<= profile_target` | Profile-specific FPR ceiling |

### 3.5 Profile-Specific FPR Targets

| Profile | FPR Target | TPR Target (Soft) | Use Case |
|---------|------------|-------------------|----------|
| `balanced` | ≤ 5.0% | ≥ 85% | Default production profile |
| `hr_sensitive` | ≤ 2.0% | ≥ 70% | High-risk decision monitoring |
| `aggressive` | ≤ 10.0% | ≥ 95% | Early warning systems |
| `conservative` | ≤ 1.0% | ≥ 60% | Regulatory compliance |

### 3.6 Required Artifacts

| Artifact | Path | Retention |
|----------|------|-----------|
| `calibration_report.md` | `artifacts/tier_b/{profile}/calibration_report.md` | 90 days |
| `metrics.csv` | `artifacts/tier_b/{profile}/metrics.csv` | 90 days |
| `evidence_bundle.tar.gz` | `artifacts/tier_b/{profile}/evidence_bundle.tar.gz` | 90 days |
| `sweep_summary.csv` | `artifacts/tier_b/{profile}/sweep_summary.csv` | 90 days |
| `CHANGELOG_entry.md` | `artifacts/tier_b/{profile}/CHANGELOG_entry.md` | 90 days |

### 3.7 Evidence Bundle Contents

```
evidence_bundle.tar.gz/
├── config_snapshot.yaml       # Frozen config at test time
├── determinism_hashes.json    # All determinism markers
├── raw_results.jsonl          # Full test output
├── false_positives.jsonl      # All FP cases for review
├── git_commit.txt             # Commit hash
└── run_manifest.json          # Full metadata
```

### 3.8 CI Configuration

```yaml
tier_b_profile_calibration:
  stage: test
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
      changes:
        - config/ai_drift_profiles/**
        - apps/app_ai_drift/lib/ai_drift/trinity/trinity_config.ex
  script:
    - bash scripts/ai_drift/tier_b_calibration.sh --profile $PROFILE --cases 2000 --seed 54321
  artifacts:
    paths:
      - artifacts/tier_b/
    expire_in: 90 days
  parallel:
    matrix:
      - PROFILE: [balanced, hr_sensitive, aggressive, conservative]
  allow_failure: false
```

---

## 4. Tier C — Mega Validation

### 4.1 Purpose

Enterprise-grade, release-blocking validation. Provides auditable proof that the default profile meets governance requirements before release.

### 4.2 Specification

| Parameter | Value |
|-----------|-------|
| **Run Size** | 12,000 cases (full standard dataset) |
| **Dataset** | `artifacts/ai_drift_mega_12000.jsonl` |
| **Seed** | `99999` (pinned) |
| **Timeout** | 60 minutes |
| **Parallelism** | 16 workers |

### 4.3 Trigger Conditions

Run **only** when:
- Before any release tag (`v*.*.*`)
- Default profile changes (currently `balanced`)
- Baseline dataset changes (`artifacts/ai_drift_mega_*.jsonl`)
- Major statistical algorithm changes

### 4.4 Hard Gates (BLOCKING)

| Gate | Threshold | Description |
|------|-----------|-------------|
| `errors` | `== 0` | No runtime errors |
| `nondeterminism` | `== 0` | Deterministic execution |
| `contradictions` | `== 0` | No logical contradictions |
| `FPR` | `<= 5.0%` | Default profile FPR ceiling |
| `TPR` | `>= 80%` | Minimum true positive rate |

### 4.5 Required Artifacts

| Artifact | Path | Retention |
|----------|------|-----------|
| `mega_validation_report.md` | `artifacts/tier_c/mega_validation_report.md` | Permanent |
| `metrics.csv` | `artifacts/tier_c/metrics.csv` | Permanent |
| `evidence_bundle.tar.gz` | `artifacts/tier_c/evidence_bundle.tar.gz` | Permanent |
| `frozen_config.yaml` | `artifacts/tier_c/frozen_config.yaml` | Permanent |
| `CHANGELOG.md` | Updated in repo root | Permanent |
| `SEADF_confirmation.json` | `artifacts/tier_c/SEADF_confirmation.json` | Permanent |

### 4.6 Frozen Config Version

Upon successful Mega Validation, the config is stamped:

```yaml
# frozen_config.yaml
version: "2026-02-19-v1.0.0"
profile: balanced
frozen_at: "2026-02-19T17:00:00Z"
frozen_by: "CI/mega_validation"
git_commit: "4e4b4d96b7..."
mega_run_id: "mega_20260219_170000"
governance_status: "FROZEN_UNDER_GOVERNANCE"
```

### 4.7 CI Configuration

```yaml
tier_c_mega_validation:
  stage: release_gate
  rules:
    - if: $CI_COMMIT_TAG =~ /^v\d+\.\d+\.\d+$/
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
      changes:
        - config/ai_drift_profiles/balanced.yaml
        - artifacts/ai_drift_mega_*.jsonl
  script:
    - bash scripts/ai_drift/tier_c_mega.sh --cases 12000 --seed 99999
    - bash scripts/ai_drift/freeze_config.sh --profile balanced
  artifacts:
    paths:
      - artifacts/tier_c/
    expire_in: never
  allow_failure: false
```

---

## 5. Determinism & Environment Lock Rules

### 5.1 Mandatory Run Metadata

Every test run **MUST** log:

| Field | Source | Example |
|-------|--------|---------|
| `git_commit` | `git rev-parse HEAD` | `4e4b4d96b7...` |
| `harness_version` | `scripts/ai_drift/VERSION` | `1.0.0` |
| `trinity_config_version` | Config file header | `2026-02-19-v1.0.0` |
| `dataset_seed` | CLI parameter | `12345` |
| `dataset_hash` | `sha256sum dataset.jsonl` | `abc123...` |
| `determinism_hash` | Computed from outputs | `def456...` |
| `elixir_version` | `elixir --version` | `1.19.0` |
| `otp_version` | `erl -eval ...` | `27.0` |

### 5.2 Comparability Rules

| Condition | Comparable? |
|-----------|-------------|
| Same `git_commit`, same `dataset_hash`, same `harness_version` | ✅ Yes |
| Different `git_commit`, same `dataset_hash` | ✅ Yes (cross-version) |
| Different `dataset_hash` | ❌ No |
| Different `harness_version` | ❌ No |
| Different `elixir_version` or `otp_version` | ⚠️ Requires manual review |

### 5.3 Determinism Hash Computation

```elixir
# Pseudocode for determinism_hash
determinism_hash = :crypto.hash(:sha256, [
  for case <- sorted_cases do
    [case.input_hash, case.output.detected, case.output.trinity_level]
  end
])
|> Base.encode16(case: :lower)
```

---

## 6. Governance & Versioning Workflow

### 6.1 Profile Change Workflow

```
┌─────────────────────────────────────────────────────────────┐
│  1. Developer proposes threshold change                      │
│     └─> Update config/ai_drift_profiles/{profile}.yaml      │
│                                                              │
│  2. CI triggers Tier B (Profile Calibration)                 │
│     └─> 2000 cases, profile-specific FPR gate               │
│                                                              │
│  3. If PASS:                                                 │
│     ├─> Generate evidence_bundle.tar.gz                     │
│     ├─> Update CHANGELOG with calibration entry             │
│     └─> Merge allowed                                        │
│                                                              │
│  4. If FAIL:                                                 │
│     └─> Block merge, require adjustment                      │
└─────────────────────────────────────────────────────────────┘
```

### 6.2 Default Profile Change Workflow

```
┌─────────────────────────────────────────────────────────────┐
│  1. Developer proposes default profile change               │
│     └─> Update config/ai_drift_profiles/balanced.yaml       │
│                                                              │
│  2. CI triggers Tier B + Tier C                             │
│     ├─> Tier B: 2000 cases (calibration)                    │
│     └─> Tier C: 12000 cases (mega validation)               │
│                                                              │
│  3. If BOTH PASS:                                           │
│     ├─> Generate frozen_config.yaml                         │
│     ├─> Generate SEADF_confirmation.json                    │
│     ├─> Update CHANGELOG with release entry                 │
│     └─> Merge + tag release allowed                         │
│                                                              │
│  4. If ANY FAIL:                                            │
│     └─> Block all, require rework                           │
└─────────────────────────────────────────────────────────────┘
```

### 6.3 CHANGELOG Entry Format

```markdown
## [2026-02-19] AI Drift Profile Calibration

### Profile: balanced
- **FPR**: 4.2% (target: ≤5.0%) ✅
- **TPR**: 87.3% (target: ≥80%) ✅
- **Cases**: 2000
- **Seed**: 54321
- **Evidence Bundle**: `artifacts/tier_b/balanced/evidence_bundle.tar.gz`

### Governance
- Config Version: `2026-02-19-v1.0.0`
- Commit: `4e4b4d96b7`
- Approver: CI/tier_b_calibration
```

---

## 7. CI Trigger Matrix

| File Pattern | Tier A | Tier B | Tier C |
|--------------|--------|--------|--------|
| `apps/app_ai_drift/lib/ai_drift/detection/**` | ✅ | ❌ | ❌ |
| `apps/app_ai_drift/lib/ai_drift/statistics/**` | ✅ | ❌ | ❌ |
| `apps/app_ai_drift/lib/ai_drift/trinity/**` | ✅ | ✅ | ❌ |
| `apps/app_ai_drift/lib/ai_drift/qeve_lite/**` | ✅ | ❌ | ❌ |
| `apps/app_ai_drift_web/lib/**/drift_controller.ex` | ✅ | ❌ | ❌ |
| `config/ai_drift_profiles/*.yaml` | ❌ | ✅ | ❌ |
| `config/ai_drift_profiles/balanced.yaml` | ❌ | ✅ | ✅ |
| `artifacts/ai_drift_mega_*.jsonl` | ❌ | ❌ | ✅ |
| Release tag `v*.*.*` | ❌ | ❌ | ✅ |

---

## 8. Artifact & Retention Matrix

| Tier | Artifact | Path | Retention |
|------|----------|------|-----------|
| A | `validation_report.md` | `artifacts/tier_a/` | 14 days |
| A | `metrics.csv` | `artifacts/tier_a/` | 14 days |
| A | `run_manifest.json` | `artifacts/tier_a/` | 14 days |
| A | `determinism_log.txt` | `artifacts/tier_a/` | 14 days |
| B | `calibration_report.md` | `artifacts/tier_b/{profile}/` | 90 days |
| B | `metrics.csv` | `artifacts/tier_b/{profile}/` | 90 days |
| B | `evidence_bundle.tar.gz` | `artifacts/tier_b/{profile}/` | 90 days |
| B | `sweep_summary.csv` | `artifacts/tier_b/{profile}/` | 90 days |
| B | `CHANGELOG_entry.md` | `artifacts/tier_b/{profile}/` | 90 days |
| C | `mega_validation_report.md` | `artifacts/tier_c/` | Permanent |
| C | `metrics.csv` | `artifacts/tier_c/` | Permanent |
| C | `evidence_bundle.tar.gz` | `artifacts/tier_c/` | Permanent |
| C | `frozen_config.yaml` | `artifacts/tier_c/` | Permanent |
| C | `SEADF_confirmation.json` | `artifacts/tier_c/` | Permanent |

---

## 9. Final Freeze Definition

### 9.1 Freeze Criteria

A profile configuration is marked **FROZEN UNDER GOVERNANCE** when:

1. ✅ Tier B calibration passes for that profile
2. ✅ Tier C mega validation passes (if default profile)
3. ✅ Evidence bundle generated and archived
4. ✅ CHANGELOG updated with calibration entry
5. ✅ SEADF confirmation received (if default profile)
6. ✅ `frozen_config.yaml` stamped with version

### 9.2 Freeze Enforcement

Once frozen:

| Action | Allowed? |
|--------|----------|
| Read config | ✅ Yes |
| Use in production | ✅ Yes |
| Modify thresholds silently | ❌ No |
| Modify without Tier B pass | ❌ No |
| Modify default without Tier C pass | ❌ No |

### 9.3 Unfreeze Procedure

To modify a frozen profile:

1. Create new config version with incremented version number
2. Pass Tier B calibration with evidence bundle
3. If default profile: Pass Tier C mega validation
4. Update CHANGELOG with modification rationale
5. Archive old frozen config
6. Stamp new frozen config

---

## 10. Appendix: Script Interface

### 10.1 Tier A Script

```bash
scripts/ai_drift/tier_a_correctness.sh \
  --cases 1000 \
  --seed 12345 \
  --output-dir artifacts/tier_a \
  --fail-on-error \
  --fail-on-nondeterminism \
  --fail-on-contradiction
```

### 10.2 Tier B Script

```bash
scripts/ai_drift/tier_b_calibration.sh \
  --profile balanced \
  --cases 2000 \
  --seed 54321 \
  --output-dir artifacts/tier_b/balanced \
  --fpr-target 0.05 \
  --generate-evidence-bundle
```

### 10.3 Tier C Script

```bash
scripts/ai_drift/tier_c_mega.sh \
  --cases 12000 \
  --seed 99999 \
  --output-dir artifacts/tier_c \
  --fpr-target 0.05 \
  --tpr-target 0.80 \
  --generate-evidence-bundle \
  --seadf-confirm
```

### 10.4 Freeze Script

```bash
scripts/ai_drift/freeze_config.sh \
  --profile balanced \
  --mega-run-id mega_20260219_170000 \
  --output artifacts/tier_c/frozen_config.yaml
```

---

## Document Control

| Version | Date | Author | Change |
|---------|------|--------|--------|
| 1.0.0 | 2026-02-19 | ARCHER SUPREME | Initial release |

---

**END OF DOCUMENT**

*This document is a formal governance artifact. Changes require Tier B/C validation.*
