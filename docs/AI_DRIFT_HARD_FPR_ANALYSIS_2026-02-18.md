# AI Drift — HARD_FPR Empirical Analysis Report

**Date**: 2026-02-18
**Run**: `artifacts/mega_runs/20260218_104540/balanced/ai_drift_validation_metrics.csv`
**Method**: Pure empirical analysis from raw CSV data. No code modified.

---

## Phase 0 — Data Source

| Metric | Value |
|--------|-------|
| CSV path | `artifacts/mega_runs/20260218_104540/balanced/ai_drift_validation_metrics.csv` |
| Total rows | 11 983 |
| VALID rows (`result == PASS`) | 9 649 |

---

## Phase 1 — Baseline Confusion Matrix

Definition:

- **FP** = `expected_drift == false` AND `trinity_level == "critical"`
- **TN** = `expected_drift == false` AND `trinity_level != "critical"`
- **TP** = `expected_drift == true`  AND `trinity_level == "critical"`
- **FN** = `expected_drift == true`  AND `trinity_level != "critical"`

| Metric | Value |
|--------|-------|
| FP | 1 753 |
| TN | 4 011 |
| TP | 3 885 |
| FN | 0 |
| **HARD_FPR** | **0.304129** (30.41 %) |
| **HARD_TPR** | **1.000000** (100.00 %) |

**Sanity check**: FP + TN + TP + FN = 9 649 = VALID rows ✅

### Interpretation

Trinity classification marks **every** drift case as critical (TPR = 100%), but also incorrectly marks **30.4%** of no-drift cases as critical. The system is maximally sensitive and maximally noisy at the same time.

---

## Phase 2 — Distribution Analysis: False Positives vs True Negatives

`expected_drift == false` only, split by `trinity_level`.

| Signal | Group | mean | p50 | p75 | p90 | p95 | p99 |
|--------|-------|------|-----|-----|-----|-----|-----|
| p_value | FP (critical) | 0.004590 | 0.000000 | 0.001555 | 0.017942 | 0.031661 | 0.047104 |
| p_value | TN (non-critical) | 0.527406 | 0.527189 | 0.778707 | 0.923552 | 0.972925 | 1.000000 |
| confidence | FP (critical) | 0.998395 | 1.000000 | 1.000000 | 1.000000 | 1.000000 | 1.000000 |
| confidence | TN (non-critical) | 0.596992 | 0.613977 | 0.747613 | 0.925141 | 0.951108 | 0.972767 |

**Key observations:**

- `p_value`: FP median = 0.000000, TN median = 0.527 → **strong separation**
- `confidence`: FP median = 1.000, TN median = 0.614 → **FP has higher confidence than TN**

This is counter-intuitive: false positives are being reported with *higher confidence* than true negatives. This is a fundamental calibration failure.

---

## Phase 3 — Distribution Comparison: FP vs TP

| Signal | Group | mean | p50 | p75 | p90 | p95 | p99 |
|--------|-------|------|-----|-----|-----|-----|-----|
| p_value | FP (no-drift, critical) | 0.004590 | 0.000000 | 0.001555 | 0.017942 | 0.031661 | 0.047104 |
| p_value | TP (drift, critical) | 0.004015 | 0.000000 | 0.000041 | 0.008899 | 0.026248 | 0.080917 |
| confidence | FP (no-drift, critical) | 0.998395 | 1.000000 | 1.000000 | 1.000000 | 1.000000 | 1.000000 |
| confidence | TP (drift, critical) | 0.998577 | 1.000000 | 1.000000 | 1.000000 | 1.000000 | 1.000000 |

**Verdict**: FP and TP distributions are **statistically indistinguishable** in both `p_value` and `confidence`.

- Both groups have p_value median = 0.000000
- Both groups have confidence median = 1.000000
- The two populations overlap almost perfectly

---

## Phase 4 — Candidate Stage-1 Rule Search

Tested rule families using empirical percentiles:

1. `p_value ≤ X`
2. `confidence ≥ Y`
3. `p_value ≤ X AND confidence ≥ Y`

**Target criteria**: `no_drift_pass ≤ 5%` AND `drift_pass ≥ 85%`

### Results Table (selected candidates)

| Rule | no_drift_pass | drift_pass | Meets target? |
|------|---------------|------------|---------------|
| `p_value ≤ 0.000000` (FP p1) | 0.31% | 5.15% | ❌ |
| `p_value ≤ 0.000000` (FP p2) | 0.62% | 21.24% | ❌ |
| `p_value ≤ 0.000000` (FP p5) | 1.54% | 23.86% | ❌ |
| `p_value ≤ 0.000000` (FP p10) | 3.09% | 32.07% | ❌ |
| `p_value ≤ 0.000000` (FP p15) | 4.56% | 46.90% | ❌ |
| `p_value ≤ 0.000000` (FP p20) | 6.09% | 53.31% | ❌ |
| `confidence ≥ 1.000000` | 9.91% | 57.86% | ❌ |
| `p_value ≤ X AND confidence ≥ Y` (various) | 1.54–6.09% | 23.86–53.31% | ❌ |

**No candidate rule** satisfies both conditions simultaneously.

The closest viable operating point:

| Rule | no_drift_pass | drift_pass |
|------|---------------|------------|
| `p_value ≤ 0.000000` (FP p15) | 4.56% | 46.90% |

This achieves `no_drift_pass ≤ 5%` but sacrifices TPR to only 46.9% — far below the required 85%.

---

## Phase 5 — Final Verdict

### Summary

| Metric | Value |
|--------|-------|
| Baseline HARD_FPR | 30.41% |
| Baseline HARD_TPR | 100.00% |
| Target HARD_FPR | ≤ 5% |
| Target HARD_TPR | ≥ 85% |
| Best achievable (p_value gate only) | FPR ≈ 5%, TPR ≈ 47% |
| Target achievable? | **NO** |

### Root Cause

Trinity assigns `trinity_level = "critical"` to all drift cases AND 30.4% of no-drift cases. The FP and TP populations in `(p_value, confidence)` space are **statistically identical** — both cluster at `p_value ≈ 0` and `confidence ≈ 1.0`. There is no linear threshold separating them.

The problem is not a missing Stage-1 gate — the problem is that the **upstream signal generation is not discriminative** between true and false positives.

### Verdict

## NO SEPARABLE BOUNDARY FOUND — REDESIGN REQUIRED

A Stage-1 HARD_DRIFT_GATE using only `p_value` and `confidence` **cannot** achieve enterprise targets (≤5% FPR, ≥85% TPR) with the current Trinity output.

---

## Required Next Steps (design-level only)

1. **Recalibrate Trinity thresholds** — The `critical` level is being assigned too aggressively. The threshold for `critical` must be raised to require stronger evidence.

2. **Add discriminative signals** — Introduce additional signals (e.g., effect size, number of significant tests, per-test p-value spread, ensemble agreement ratio) that differ between genuine drift and statistical noise.

3. **Separate ensemble components** — Instead of aggregating into a single `confidence` score, expose per-detector signals (KS, AD, mean-shift) individually to enable multi-dimensional gating.

4. **Consider HARD_DRIFT_GATE at pre-Trinity stage** — Apply the gate *before* Trinity aggregation, using raw per-test statistics, not after.

---

*Report generated: 2026-02-18*
*Data source: `artifacts/mega_runs/20260218_104540/balanced/ai_drift_validation_metrics.csv`*
*Method: Pure empirical analysis — no code modified*
