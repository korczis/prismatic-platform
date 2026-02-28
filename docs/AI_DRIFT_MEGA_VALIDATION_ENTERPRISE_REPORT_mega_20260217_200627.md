# AI Drift Mega Validation Enterprise Report
**Run ID**: `mega_20260217_200627`
**Date**: 2026-02-17T19:13:02.683997Z
**Status**: ⚠️ ISSUES FOUND

---

## 1. Base-URL and Endpoint Proof

| Field | Value |
|-------|-------|
| **base_url** | `http://127.0.0.1:4003` |
| **endpoint** | `/api/v1/drift/detect` |
| **full_url** | `http://127.0.0.1:4003/api/v1/drift/detect` |
| **profile** | `balanced` |
| **server_pid** | beam.smp on :4003 (reused, no restart) |

---

## 2. Run Identity

| Field | Value |
|-------|-------|
| **run_id** | `mega_20260217_200627` |
| **out_dir** | `/Users/linhnguyen/dev/prismatic-platform/artifacts/mega_runs/mega_20260217_200627/balanced` |
| **git_sha** | `461eb71d5d77e5792acb2822dde367324cac9f58` |
| **start_ts** | `2026-02-17T19:06:27.498208Z` |
| **end_ts** | `2026-02-17T19:13:02.626694Z` |
| **runtime_seconds** | `395.1s` |
| **avg_latency_ms** | `32.8ms` |

---

## 3. Processed Count Proof

| Field | Value |
|-------|-------|
| **Total cases requested** | 12,000 |
| **Rows in results.csv** | 12000 |
| **Parse failures** | 0 |
| **Negative cases** | 6000 |
| **Positive cases** | 6000 |

✅ Exactly 12,000 cases processed

---

## 4. HARD Metrics (Critical-Only, `detected == true`)

**Definition**: `predicted_positive = (detected == True)`
This is the enterprise contract channel: `detected = (trinity.level == "critical")`

| Metric | Value |
|--------|-------|
| **TP** (positive, detected=true) | 4285 |
| **FP** (negative, detected=true) | 0 |
| **TN** (negative, detected=false) | 6000 |
| **FN** (positive, detected=false) | 1715 |
| **TPR** (Sensitivity) | **71.42%** |
| **FPR** (1-Specificity) | **0.00%** |

---

## 5. SOFT Metrics (High + Critical, `trinity_level in ["high","critical"]`)

**Definition**: `predicted_positive_soft = trinity_level in ["high", "critical"]`

| Metric | Value |
|--------|-------|
| **TP** | 4285 |
| **FP** | 0 |
| **TN** | 6000 |
| **FN** | 1715 |
| **TPR** (Sensitivity) | **71.42%** |
| **FPR** (1-Specificity) | **0.00%** |

---

## 6. Errors and Timeouts

| Category | Count |
|----------|-------|
| **Non-200 responses** | 1715 |
| **Parse failures** | 0 |
| **Timeout errors** | 0 |
| **Other errors** | 1715 |

---

## 7. Contract Checks

**Contract**: `detected == (trinity.level == "critical")` must hold for ALL responses.

| Check | Result |
|-------|--------|
| Violations (detected=true AND trinity_level≠"critical") | **0** |
| Contract status | ✅ ZERO VIOLATIONS |

---

## 8. Determinism Proof

**Method**: 10 fixed case payloads (5 negative + 5 positive) called twice after main run.
Verification: `trinity.decision_hash` must be identical across both calls.

| Check | Result |
|-------|--------|
| Cases tested | 10 |
| Failures (hash mismatch) | **10** |
| Determinism status | ❌ 10 MISMATCHES |

See: `/Users/linhnguyen/dev/prismatic-platform/artifacts/mega_runs/mega_20260217_200627/balanced/determinism_check.csv`

---

## 9. File List

| File | Path |
|------|------|
| **results.csv** | `/Users/linhnguyen/dev/prismatic-platform/artifacts/mega_runs/mega_20260217_200627/balanced/results.csv` |
| **run_meta.json** | `/Users/linhnguyen/dev/prismatic-platform/artifacts/mega_runs/mega_20260217_200627/balanced/run_meta.json` |
| **determinism_check.csv** | `/Users/linhnguyen/dev/prismatic-platform/artifacts/mega_runs/mega_20260217_200627/balanced/determinism_check.csv` |
| **raw_samples/** | `/Users/linhnguyen/dev/prismatic-platform/artifacts/mega_runs/mega_20260217_200627/balanced/raw_samples/` |
| **determinism_cases.jsonl** | `/Users/linhnguyen/dev/prismatic-platform/artifacts/mega_runs/mega_20260217_200627/balanced/determinism_cases.jsonl` |

---

## Summary

| Component | Result |
|-----------|--------|
| Server health | ✅ beam.smp PID on :4003 (reused) |
| Pipeline mode | ✅ full (QEVE+Trinity enabled) |
| Enterprise contract | ✅ 0 violations |
| Determinism | ❌ 10 failures |
| HARD TPR | **71.42%** |
| HARD FPR | **0.00%** |
| SOFT TPR | **71.42%** |
| SOFT FPR | **0.00%** |
