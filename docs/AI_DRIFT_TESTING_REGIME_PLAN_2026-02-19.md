# AI Drift Testing Regime Plan

**Version**: 1.2.0
**Date**: 2026-02-19 (Updated)
**Status**: APPROVED - Governance Document
**Classification**: HR-Enterprise Testing Strategy (Operationally Hardened)
**Contract**: `detected == (trinity.level == :critical)` (FROZEN)

---

## Document Changelog

### Version 1.2.0 - Operational Hardening
- **Failure Taxonomy (P0/P1/P2)**: Added comprehensive failure classification system with response protocols
- **Stop-the-Line Rules**: Non-negotiable failure response matrix with authority requirements
- **Tier C Preconditions**: Mandatory admission criteria (Tier A/B GREEN, config lock, no P0 outstanding)
- **Execution Modes**: Local Safe Fast Path (8/100/64) vs CI High Throughput (16/200/256) with explicit parameters
- **Two-Phase Protocol**: 500-case warm-up gate before 12k mega run with P0-only validation
- **Fail-Fast Rules**: Immediate abort on P0 failures, heuristic FPR abort at 2x target after 1000 cases
- **Run Validity Checklist**: Pre-flight verification covering config, environment, state, mode, determinism
- **Enhanced Matrices**: Updated CI trigger and artifact matrices with precondition logic and new artifacts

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

## 2. Failure Taxonomy

**P0/P1/P2 Classification System** - All test failures MUST be classified according to severity and impact on system integrity.

### 2.1 P0: System Correctness (CRITICAL)

**Definition**: Violations of core system contracts and invariants that compromise basic functionality.

**Examples**:
- Trinity contract violation: `detected != (trinity.level == :critical)`
- Process crashes, timeouts, or unhandled exceptions
- Database constraint violations or data corruption
- Authentication/authorization bypass
- Memory leaks or resource exhaustion

**Response**: **STOP THE LINE** - No further testing until resolved. No tuning, no parameter changes, no engine modifications.

### 2.2 P1: Numerical/Sanity (HIGH)

**Definition**: Mathematical inconsistencies, boundary violations, or sanity check failures that indicate algorithmic problems.

**Examples**:
- P-values outside [0,1] range
- Confidence scores < 0 or > 1
- NaN/Infinity in calculations
- Determinism hash mismatches
- Statistical test input validation failures
- Impossible probability combinations

**Response**: **MANDATORY INVESTIGATION** - Must be resolved before engine changes. Tuning allowed only if P1 originated from parameter misconfiguration.

### 2.3 P2: Product/Calibration (MEDIUM)

**Definition**: Calibration drift, false positive/negative rates outside acceptable ranges, or product behavior inconsistent with business requirements.

**Examples**:
- FPR exceeding profile targets (balanced >2%, hr_sensitive >1%, etc.)
- Confidence calibration drift (confidence vs actual accuracy mismatch)
- Performance degradation beyond SLA thresholds
- Profile behavioral changes without explicit configuration updates

**Response**: **ENGINE FREEZE** - No engine algorithm changes until resolved. Profile tuning permitted. Business rule adjustments allowed.

---

## 3. Stop-the-Line Rules (NON-NEGOTIABLE)

### 3.1 Failure Response Matrix

| Failure Type | Tuning Allowed | Engine Changes | Deployment | Authority Required |
|--------------|----------------|----------------|------------|-------------------|
| **P0** | ❌ FORBIDDEN | ❌ FORBIDDEN | ❌ BLOCKED | COSMIC CLEARANCE |
| **P1** | ⚠️ Config-only | ❌ FORBIDDEN | ❌ BLOCKED | SUPREME AUTHORITY |
| **P2** | ✅ Profile tuning | ❌ FORBIDDEN | ⚠️ Conditional | STANDARD AUTHORITY |

### 3.2 One Dimension Rule

**MANDATORY**: Only ONE configuration dimension may be modified per iteration. No simultaneous profile + threshold + algorithm changes.

**Valid Single Changes**:
- ✅ Profile threshold adjustment only
- ✅ Statistical algorithm change only
- ✅ Trinity logic modification only
- ❌ Profile + algorithm simultaneously
- ❌ Threshold + Trinity logic simultaneously

### 3.3 P0 → No Tuning Protocol

When P0 failures occur:
1. **HALT ALL** parameter modifications immediately
2. **FOCUS ONLY** on P0 root cause resolution
3. **NO BYPASS** - All other work blocked until P0 cleared
4. **SEADF ESCALATION** - P0 triggers immediate SEADF investigation

### 3.4 P2 → No Engine Changes Protocol

When P2 failures occur:
1. **ENGINE FREEZE** - No algorithmic modifications allowed
2. **PROFILE TUNING ONLY** - Threshold adjustments permitted
3. **BUSINESS RULE UPDATES** - Product behavior rules may be adjusted
4. **CALIBRATION DRIFT** - Recalibration procedures allowed

---

## 4. Tier A — Engine Correctness Suite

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

### 4.2 Mega Preconditions (Admission Criteria)

**MANDATORY REQUIREMENTS** - Tier C execution is BLOCKED unless ALL preconditions are satisfied:

| Precondition | Verification | Authority |
|--------------|--------------|-----------|
| **Tier A GREEN** | Latest Tier A run passed all hard gates on same commit | Automatic |
| **Tier B GREEN** | Latest Tier B run passed for same config version | Automatic |
| **Config Version Lock** | Configuration locked and versioned | Config Management |
| **Harness Version Match** | Test harness version >= minimum required | Version Control |
| **Dataset Integrity** | SHA256 hash verified against known good baseline | Data Integrity |
| **No P0 Outstanding** | Zero active P0 failures in system | Issue Tracking |

**Admission Gate**: If ANY precondition fails, Tier C execution is FORBIDDEN. Must resolve all admission criteria before proceeding.

### 4.3 Tier C Execution Modes

**Two execution paths** optimized for different contexts while maintaining identical validation rigor:

#### 4.3.1 Local Safe Fast Path

**Use Case**: Developer validation, rapid iteration, debugging failed runs

| Parameter | Value | Rationale |
|-----------|-------|-----------|
| `parallelism` | 8 | Safe for laptop/workstation resources |
| `batch_size` | 100 | Conservative memory usage |
| `max_inflight` | 64 | Prevents resource exhaustion |
| `timeout_per_case` | 5 seconds | Generous for local debugging |
| `retry_attempts` | 3 | Account for local network issues |

```bash
# Local Safe Fast Path
bash scripts/ai_drift/tier_c_mega.sh \
  --mode local \
  --parallelism 8 \
  --batch-size 100 \
  --max-inflight 64 \
  --cases 12000
```

#### 4.3.2 CI High Throughput Path

**Use Case**: Release pipeline, automated validation, maximum speed

| Parameter | Value | Rationale |
|-----------|-------|-----------|
| `parallelism` | 16 | Leverage CI server resources |
| `batch_size` | 200 | Optimize network round-trips |
| `max_inflight` | 256 | Maximum concurrent requests |
| `timeout_per_case` | 2 seconds | Aggressive for CI reliability |
| `retry_attempts` | 1 | Fail-fast in CI environment |

```bash
# CI High Throughput Path
bash scripts/ai_drift/tier_c_mega.sh \
  --mode ci \
  --parallelism 16 \
  --batch-size 200 \
  --max-inflight 256 \
  --cases 12000
```

**Mode Selection**: Automatic based on environment variable `$CI_ENVIRONMENT_NAME` (CI path) or manual via `--mode` flag.

### 4.4 Tier C Two-Phase Protocol (Warm-up Gate)

**Phase 1: Warm-up Gate (500 cases)**

Before executing the full 12,000-case mega run, a 500-case warm-up MUST pass:

| Phase | Cases | Purpose | Hard Gates |
|-------|-------|---------|------------|
| **Warm-up** | 500 | Early failure detection, system health check | P0 ONLY |
| **Mega Run** | 12,000 | Full validation | P0 + P1 + P2 |

**Warm-up Gate Logic**:
```bash
# Phase 1: Warm-up (500 cases, P0 gates only)
if ! bash scripts/ai_drift/tier_c_warmup.sh --cases 500 --seed 99999; then
  echo "WARMUP FAILED - P0 issues detected. Aborting mega run."
  exit 1
fi

# Phase 2: Mega Run (12,000 cases, all gates)
bash scripts/ai_drift/tier_c_mega.sh --cases 12000 --seed 99999
```

**Warm-up Gates** (P0 only):
- ✅ `errors == 0` - No runtime errors
- ✅ `contradictions == 0` - No logical contradictions
- ✅ `nondeterminism == 0` - Deterministic execution
- ❌ **FPR/TPR NOT GATED** - Metrics not evaluated in warm-up

**Artifacts**: `warm_up_report.md` saved to `artifacts/tier_c/warmup/` for investigation

### 4.5 Tier C Fail-Fast Rules

**Abort Conditions** - Mega run terminates early if any condition triggers:

| Rule | Threshold | Cases Evaluated | Action |
|------|-----------|-----------------|--------|
| `abort_on_errors` | >= 1 error | Any | **IMMEDIATE ABORT** |
| `abort_on_nondeterminism` | >= 1 mismatch | Any | **IMMEDIATE ABORT** |
| `abort_on_contradictions` | >= 1 contradiction | Any | **IMMEDIATE ABORT** |
| `abort_on_fpr_heuristic` | FPR > 2x target | After 1,000 cases | **HEURISTIC ABORT** |

**Heuristic FPR Abort**: After 1,000 cases, if observed FPR > 4.0% (2x the 2.0% target), abort immediately to save resources. This prevents running the full 12,000 cases when early trend indicates certain failure.

**Early Abort Benefits**:
- ⚡ **Resource Efficiency**: Save 92% of compute time on doomed runs
- 🚀 **Fast Feedback**: Developer gets failure signal in ~5 minutes vs 60 minutes
- 💰 **Cost Optimization**: Reduce CI costs on obvious failures

### 4.6 Specification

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

## 6. Run Validity Checklist

**Mandatory Pre-execution Verification** - EVERY test run (Tier A/B/C) MUST complete this checklist before execution begins.

### 6.1 Configuration Validity

| Check | Verification | Required For |
|-------|--------------|--------------|
| **Commit Hash** | `git rev-parse HEAD` matches expected commit | All tiers |
| **Harness Version** | `scripts/ai_drift/VERSION` >= minimum required | All tiers |
| **Config Version** | Trinity config header matches locked version | All tiers |
| **Seed Verification** | CLI seed parameter matches tier specification | All tiers |
| **Dataset Hash** | `sha256sum dataset.jsonl` matches baseline | All tiers |

### 6.2 Environment Validity

| Check | Verification | Required For |
|-------|--------------|--------------|
| **Elixir Version** | `elixir --version` in supported range | All tiers |
| **OTP Version** | `erl -eval ...` in supported range | All tiers |
| **Service Health** | All dependent services responding | All tiers |
| **Resource Availability** | Memory/CPU/disk sufficient for tier | All tiers |

### 6.3 State Validity

| Check | Verification | Required For |
|-------|--------------|--------------|
| **Clean Git State** | No uncommitted changes in test paths | All tiers |
| **No P0 Outstanding** | Issue tracking confirms zero active P0s | Tier C only |
| **Lock Manifest** | Lock file present and valid for config version | Tier C only |
| **Preconditions Met** | Tier A/B green for same commit/config | Tier C only |

### 6.4 Execution Mode Validity

| Check | Verification | Required For |
|-------|--------------|--------------|
| **Mode Selection** | `--mode local|ci` matches environment | Tier C only |
| **Warm-up Ready** | Warm-up dataset and script available | Tier C only |
| **Parallelism Config** | Worker count matches mode specification | All tiers |
| **Timeout Config** | Per-case timeout matches mode specification | All tiers |

### 6.5 Determinism Validity

| Check | Verification | Required For |
|-------|--------------|--------------|
| **Input Determinism** | Same dataset hash + seed produces same input order | All tiers |
| **Config Determinism** | Same config version produces identical parameters | All tiers |
| **Environment Determinism** | Critical env vars locked (timezone, locale, etc.) | All tiers |
| **Hash History** | Previous determinism_hash available for comparison | Tier B, C |

### 6.6 Checklist Execution

**Pre-flight Script**: `scripts/ai_drift/preflight_check.sh` performs ALL validations:

```bash
# Example pre-flight execution
bash scripts/ai_drift/preflight_check.sh \
  --tier C \
  --mode ci \
  --commit-hash 4e4b4d96b7 \
  --config-version 2026-02-19-v1.1.0 \
  --require-preconditions

# Exit codes:
# 0: All checks pass, proceed with execution
# 1: Pre-flight failure, execution BLOCKED
# 2: Warnings present, manual review required
```

**Checklist Output**: `run_validity_report.json` saved to artifacts with pass/fail status for each check.

### 6.7 Failure Response

| Failure Type | Response | Authority |
|--------------|----------|-----------|
| **Configuration Invalid** | BLOCK execution until fixed | Automatic |
| **Environment Mismatch** | BLOCK execution, require resolution | Automatic |
| **Preconditions Failed** | BLOCK Tier C, require Tier A/B pass | Automatic |
| **P0 Outstanding** | BLOCK all execution, escalate to COSMIC | Automatic |

**No Bypass**: Pre-flight failures CANNOT be bypassed. All issues must be resolved before any test execution.

---

## 7. Default Profile Governance Rules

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

## 8. CI Trigger Matrix (with Preconditions)

| File Pattern | Tier A | Tier B | Tier C | Notes |
|--------------|--------|--------|--------|-------|
| `apps/app_ai_drift/lib/ai_drift/detection/**` | ✅ | ❌ | ❌ | Engine correctness only |
| `apps/app_ai_drift/lib/ai_drift/statistics/**` | ✅ | ❌ | ❌ | Engine correctness only |
| `apps/app_ai_drift/lib/ai_drift/trinity/**` | ✅ | ✅ | ❌ | Logic + profile calibration |
| `apps/app_ai_drift/lib/ai_drift/qeve_lite/**` | ✅ | ❌ | ❌ | Engine correctness only |
| `apps/app_ai_drift_web/lib/**/drift_controller.ex` | ✅ | ❌ | ❌ | Engine correctness only |
| `config/ai_drift_profiles/*.yaml` | ❌ | ✅ | ❌ | Non-default profile changes |
| `config/ai_drift_profiles/balanced.yaml` | ❌ | ✅ | ✅* | *Preconditions required |
| `artifacts/ai_drift_mega_*.jsonl` | ❌ | ❌ | ✅* | *Dataset changes |
| Release tag `v*.*.*` | ❌ | ❌ | ✅* | *Full preconditions |

### Tier C Precondition Matrix

| Trigger | Preconditions Required | Execution Mode |
|---------|------------------------|----------------|
| `balanced.yaml` change | Tier A GREEN + Tier B GREEN | Local or CI |
| `mega_*.jsonl` change | Tier A GREEN + Tier B GREEN + Dataset integrity | CI only |
| Release tag `v*.*.*` | Full precondition suite + No P0 outstanding | CI only |

**Legend**:
- ✅ = Automatic trigger
- ❌ = No trigger
- ✅* = Trigger only if preconditions met

---

## 9. Artifact & Retention Matrix (v1.2.0)

| Tier | Artifact | Path | Retention | New in v1.2.0 |
|------|----------|------|-----------|---------------|
| A | `validation_report.md` | `artifacts/tier_a/` | 14 days | |
| A | `metrics.csv` | `artifacts/tier_a/` | 14 days | |
| A | `run_manifest.json` | `artifacts/tier_a/` | 14 days | |
| A | `determinism_log.txt` | `artifacts/tier_a/` | 14 days | |
| A | `run_validity_report.json` | `artifacts/tier_a/` | 14 days | ✅ **NEW** |
| B | `calibration_report.md` | `artifacts/tier_b/{profile}/` | 90 days | |
| B | `metrics.csv` | `artifacts/tier_b/{profile}/` | 90 days | |
| B | `evidence_bundle.tar.gz` | `artifacts/tier_b/{profile}/` | 90 days | |
| B | `sweep_summary.csv` | `artifacts/tier_b/{profile}/` | 90 days | |
| B | `CHANGELOG_entry.md` | `artifacts/tier_b/{profile}/` | 90 days | |
| B | `run_validity_report.json` | `artifacts/tier_b/{profile}/` | 90 days | ✅ **NEW** |
| C | `warm_up_report.md` | `artifacts/tier_c/warmup/` | Permanent | ✅ **NEW** |
| C | `lock_manifest.json` | `artifacts/tier_c/` | Permanent | ✅ **NEW** |
| C | `run_validity_report.json` | `artifacts/tier_c/` | Permanent | ✅ **NEW** |
| C | `mega_validation_report.md` | `artifacts/tier_c/` | Permanent | |
| C | `metrics.csv` | `artifacts/tier_c/` | Permanent | |
| C | `evidence_bundle.tar.gz` | `artifacts/tier_c/` | Permanent | |
| C | `frozen_config.yaml` | `artifacts/tier_c/` | Permanent | |
| C | `SEADF_confirmation.json` | `artifacts/tier_c/` | Permanent | |

### New Artifact Descriptions

| Artifact | Purpose | Contents |
|----------|---------|----------|
| `warm_up_report.md` | Tier C warm-up gate validation (500 cases) | P0 gate results, early failure detection |
| `lock_manifest.json` | Configuration lock verification | Locked config version, hash, timestamp |
| `run_validity_report.json` | Pre-flight checklist results | Pass/fail status for all validity checks |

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
| 1.2.0 | 2026-02-19 | ARCHER SUPREME | Operational hardening: Failure taxonomy, stop-the-line rules, Tier C preconditions, execution modes, warm-up gate, fail-fast rules, run validity checklist |

---

**END OF DOCUMENT**

*This document is a formal governance artifact. Changes require Tier B/C validation.*
