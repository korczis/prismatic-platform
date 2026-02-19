# AI Drift Testing Regime Plan

**Version**: 1.1.0
**Date**: 2026-02-19 (Updated)
**Status**: APPROVED - Governance Document
**Classification**: HR-Enterprise Testing Strategy
**Contract**: `detected == (trinity.level == :critical)` (FROZEN)

---

## Document Changelog

### Version 1.1.0 - HR-Enterprise Hardening
- **FPR Targets Lowered**: Balanced default FPR ≤ 2.0% (was 5.0%), HR-sensitive ≤ 1.0% (was 2.0%), Conservative ≤ 0.5% (was 1.0%)
- **Determinism Tightened**: Hash now includes internal metrics (combined_p, weighted_confidence, votes_ratio) not just boolean output
- **Tier B Efficiency**: Test only changed profile(s) + default profile (not all profiles)
- **Default Profile Rules**: Explicit governance for which profile is default and change requirements
- **Enterprise Posture**: Removed any optional language, enforced strict HR-grade thresholds throughout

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

### 3.5 Profile-Specific FPR Targets (HR-Enterprise)

| Profile | FPR Target | TPR Target (Soft) | Use Case | Default? |
|---------|------------|-------------------|----------|----------|
| `balanced` | ≤ 2.0% | ≥ 85% | **HR-Enterprise default production profile** | **✅ YES** |
| `hr_sensitive` | ≤ 1.0% | ≥ 70% | High-risk decision monitoring | ❌ No |
| `aggressive` | ≤ 5.0% | ≥ 95% | Early warning systems (non-default only) | ❌ No |
| `conservative` | ≤ 0.5% | ≥ 60% | Maximum regulatory compliance | ❌ No |

**Default Profile Policy**: Only `balanced` can be the DEFAULT profile. Changing the default profile requires Tier C mega validation. The `aggressive` profile cannot be used as default due to higher FPR tolerance incompatible with HR-enterprise governance.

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

### 3.8 CI Configuration (Efficient: Changed + Default Only)

**Profile Change Detection**: Any edit to versioned Trinity configs for a profile constitutes a change requiring validation.

**Execution Strategy**: Test only the changed profile(s) + the DEFAULT profile (`balanced`) to avoid wasteful testing of unmodified profiles.

```yaml
tier_b_profile_calibration:
  stage: test
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
      changes:
        - config/ai_drift_profiles/**
        - apps/app_ai_drift/lib/ai_drift/trinity/trinity_config.ex
  script:
    # Determine changed profiles + always include default (balanced)
    - CHANGED_PROFILES=$(scripts/ai_drift/detect_changed_profiles.sh)
    - PROFILES_TO_TEST="$CHANGED_PROFILES balanced"
    - PROFILES_TO_TEST=$(echo "$PROFILES_TO_TEST" | tr ' ' '\n' | sort -u | tr '\n' ' ')
    - bash scripts/ai_drift/tier_b_calibration.sh --profiles "$PROFILES_TO_TEST" --cases 2000 --seed 54321
  artifacts:
    paths:
      - artifacts/tier_b/
    expire_in: 90 days
  allow_failure: false
```

**Example**: If `hr_sensitive.yaml` is modified, test profiles = [`hr_sensitive`, `balanced`]. If `balanced.yaml` is modified, test profiles = [`balanced`] only.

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

### 4.4 Hard Gates (BLOCKING) - HR-Enterprise

| Gate | Threshold | Description |
|------|-----------|-------------|
| `errors` | `== 0` | No runtime errors |
| `nondeterminism` | `== 0` | Deterministic execution (internal metrics stable) |
| `contradictions` | `== 0` | No logical contradictions |
| `FPR` | `<= 2.0%` | **HR-Enterprise default profile FPR ceiling** |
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

### 5.3 Determinism Hash Computation (HR-Enterprise: Internal Metrics)

**Determinism Requirement**: Determinism means internal metrics remain stable, not only the final boolean decision. This ensures algorithmic consistency across all decision components.

```elixir
# Pseudocode for determinism_hash (HR-Enterprise)
determinism_hash = :crypto.hash(:sha256, [
  for case <- sorted_cases do
    [
      case.input_hash,
      case.output.detected,                    # Boolean decision
      case.output.trinity_level,               # Trinity classification level
      Float.round(case.output.combined_p, 9),  # Combined p-value (9 decimal places)
      Float.round(case.output.weighted_confidence, 9),  # Weighted confidence (9dp)
      Float.round(case.output.votes_ratio, 9)  # Vote distribution ratio (9dp)
    ]
  end
])
|> Base.encode16(case: :lower)
```

**Internal Metrics Stability**: Any change to `combined_p`, `weighted_confidence`, or `votes_ratio` for identical inputs constitutes non-determinism and triggers gate failure.

---

## 6. Default Profile Governance Rules

### 6.1 Default Profile Definition

**Current Default Profile**: `balanced` (HR-Enterprise configuration)
- **FPR Target**: ≤ 2.0%
- **TPR Target**: ≥ 85%
- **Governance Level**: MAXIMUM (Tier C required for changes)

### 6.2 Default Profile Change Requirements

| Action | Tier A | Tier B | Tier C | SEADF | Notes |
|--------|--------|--------|--------|-------|-------|
| **Change DEFAULT profile** | ✅ Required | ✅ Required | ✅ **MANDATORY** | ✅ Required | **Only path to change default** |
| **Change non-default profile** | ✅ Required | ✅ Required | ❌ Not required | ❌ Not required | Standard profile update |
| **Modify balanced.yaml** | ✅ Required | ✅ Required | ✅ **MANDATORY** | ✅ Required | **Since balanced IS default** |

### 6.3 Default Profile Restrictions

**Profiles Eligible for Default**:
- ✅ `balanced` (current, HR-enterprise compliant)
- ✅ `conservative` (eligible, but stricter than needed)
- ✅ `hr_sensitive` (eligible, but stricter than needed)
- ❌ `aggressive` (**INELIGIBLE** - FPR 5.0% exceeds HR-enterprise governance ceiling)

**Authority**: Only Tier C mega validation can designate a new default profile. No exceptions.

---

## 7. Governance & Versioning Workflow

### 7.1 Profile Change Workflow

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

### 7.2 Default Profile Change Workflow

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

### 7.3 CHANGELOG Entry Format (HR-Enterprise)

```markdown
## [2026-02-19] AI Drift Profile Calibration

### Profile: balanced (HR-Enterprise Default)
- **FPR**: 1.8% (target: ≤2.0%) ✅
- **TPR**: 87.3% (target: ≥85%) ✅
- **Cases**: 2000
- **Seed**: 54321
- **Evidence Bundle**: `artifacts/tier_b/balanced/evidence_bundle.tar.gz`
- **Determinism**: Internal metrics stable (combined_p, weighted_confidence, votes_ratio)

### Governance
- Config Version: `2026-02-19-v1.1.0`
- Commit: `4e4b4d96b7`
- Approver: CI/tier_b_calibration
- HR-Enterprise Grade: ✅ CERTIFIED
```

---

## 8. CI Trigger Matrix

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

## 9. Artifact & Retention Matrix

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

## 10. Final Freeze Definition

### 10.1 Freeze Criteria

A profile configuration is marked **FROZEN UNDER GOVERNANCE** when:

1. ✅ Tier B calibration passes for that profile
2. ✅ Tier C mega validation passes (if default profile)
3. ✅ Evidence bundle generated and archived
4. ✅ CHANGELOG updated with calibration entry
5. ✅ SEADF confirmation received (if default profile)
6. ✅ `frozen_config.yaml` stamped with version

### 10.2 Freeze Enforcement

Once frozen:

| Action | Allowed? |
|--------|----------|
| Read config | ✅ Yes |
| Use in production | ✅ Yes |
| Modify thresholds silently | ❌ No |
| Modify without Tier B pass | ❌ No |
| Modify default without Tier C pass | ❌ No |

### 10.3 Unfreeze Procedure

To modify a frozen profile:

1. Create new config version with incremented version number
2. Pass Tier B calibration with evidence bundle
3. If default profile: Pass Tier C mega validation
4. Update CHANGELOG with modification rationale
5. Archive old frozen config
6. Stamp new frozen config

---

## 11. Appendix: Script Interface

### 11.1 Tier A Script

```bash
scripts/ai_drift/tier_a_correctness.sh \
  --cases 1000 \
  --seed 12345 \
  --output-dir artifacts/tier_a \
  --fail-on-error \
  --fail-on-nondeterminism \
  --fail-on-contradiction
```

### 11.2 Tier B Script (HR-Enterprise)

```bash
scripts/ai_drift/tier_b_calibration.sh \
  --profile balanced \
  --cases 2000 \
  --seed 54321 \
  --output-dir artifacts/tier_b/balanced \
  --fpr-target 0.02 \
  --generate-evidence-bundle
```

### 11.3 Tier C Script (HR-Enterprise)

```bash
scripts/ai_drift/tier_c_mega.sh \
  --cases 12000 \
  --seed 99999 \
  --output-dir artifacts/tier_c \
  --fpr-target 0.02 \
  --tpr-target 0.80 \
  --generate-evidence-bundle \
  --seadf-confirm
```

### 11.4 Freeze Script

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
| 1.1.0 | 2026-02-19 | ARCHER SUPREME | HR-Enterprise hardening: FPR targets lowered, determinism tightened, Tier B efficiency, default profile governance |

---

**END OF DOCUMENT**

*This document is a formal governance artifact. Changes require Tier B/C validation.*
