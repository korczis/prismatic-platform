# AI Drift — Evidence Layer S3: Quality Gate Evaluator

**Date**: 2026-02-18
**Session**: S3 — Quality Gate Evaluator
**Status**: COMPLETE
**Governing spec**: `docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md`
**Predecessor**: `docs/AI_DRIFT_EVIDENCE_LAYER_S2_BUNDLE_EXPORTER_2026-02-18.md`

---

## Files Created / Modified

| File | Lines | Status | Purpose |
|------|-------|--------|---------|
| `apps/app_ai_drift/lib/ai_drift/evidence/quality_gates.ex` | 255 | CREATED | S3 quality gate evaluator |
| `apps/app_ai_drift/test/ai_drift/evidence/quality_gates_test.exs` | 230 | CREATED | 16 tests for quality gates |
| `apps/app_ai_drift/test/support/fixtures/ai_drift/pass_low_fpr.csv` | 251 | CREATED | PASS fixture: 200 NO_DRIFT, 0 FP |
| `apps/app_ai_drift/test/support/fixtures/ai_drift/pass_boundary_fpr.csv` | 251 | CREATED | PASS boundary: 200 NO_DRIFT, 10 FP → FPR=0.05 |
| `apps/app_ai_drift/test/support/fixtures/ai_drift/fail_high_fpr.csv` | 251 | CREATED | FAIL: 200 NO_DRIFT, 11 FP → FPR=0.055 |
| `apps/app_ai_drift/test/support/fixtures/ai_drift/insufficient_sample.csv` | 151 | CREATED | HARD FAIL: 100 NO_DRIFT < 200 |
| `apps/app_ai_drift/test/support/fixtures/ai_drift/missing_column.csv` | 2 | CREATED | INVALID schema |
| `apps/app_ai_drift/lib/ai_drift/evidence/bundle_exporter.ex` | ~370 | MODIFIED | Added `validation_csv_path` opt + S3 integration |
| `apps/app_ai_drift/test/ai_drift/evidence/bundle_exporter_test.exs` | ~440 | MODIFIED | Added 5 S3 integration tests |

---

## Public API

```elixir
defmodule AppAiDrift.Evidence.QualityGates do
  @spec evaluate_gates(gate_opts()) :: {:ok, verdict_map()} | {:error, term()}
end
```

**Options:**

| Key | Type | Default | Notes |
|-----|------|---------|-------|
| `validation_csv_path` | `String.t()` | required | Path to labeled CSV |
| `determinism_failures` | `non_neg_integer()` | `0` | From bootstrap evaluator |
| `contract_violations` | `non_neg_integer()` | `0` | Contract check count |
| `tool_versions_otp` | `String.t() \| nil` | `nil` | For OTP version match check |

---

## CSV Schema (Deterministic, Explicit)

Required columns (case-sensitive):

| Column | Type | Values |
|--------|------|--------|
| `case_type` | string | `"NO_DRIFT"` \| `"DRIFT"` |
| `detected_drift` | string | `"true"` \| `"false"` |
| `result` | string | `"PASS"` \| `"FAIL"` |

`case_id` is optional (any additional columns are ignored).

**Filter rule**: Only rows where `result == "PASS"` are included in gate computation
(per governing contract §4.1).

---

## Gate Definitions

### HARD_FPR (blocking)

```
N   = count(result=="PASS" AND case_type=="NO_DRIFT")
FP  = count(result=="PASS" AND case_type=="NO_DRIFT" AND detected_drift=="true")
FPR = round_to_9dp(FP / N)

N < 200  => reason="INSUFFICIENT_SAMPLE"  => passed=false
FPR > 0.050000000 => reason="HARD_FPR_EXCEEDED" => passed=false
FPR <= 0.050000000 => gate PASS
```

**Rounding**: `CanonicalJson.round_to_9dp/1` (epsilon-free IEEE-754 half-to-even, §2.1)
**Comparison**: `rounded_fpr <= 0.05` (no tolerance, no epsilon)

### NO_DRIFT_SAMPLE_SIZE (blocking)

`N >= 200` required. `N < 200` → `INSUFFICIENT_SAMPLE` → HARD FAIL.

### DETERMINISM_FAILURES (blocking)

`determinism_failures == 0` required.

### CONTRACT_VIOLATIONS (blocking)

`contract_violations == 0` required.

### SOFT_TPR (non-blocking)

```
TP = count(result=="PASS" AND case_type=="DRIFT" AND detected_drift=="true")
D  = count(result=="PASS" AND case_type=="DRIFT")
TPR = round_to_9dp(TP / D)
warning = TPR < 0.9
```

Does not block CI. Reported in `soft_targets` map.

---

## Verdict Map Schema (per governing contract §7)

```elixir
%{
  passed: boolean(),
  reason: String.t(),  # "PASS" | "INSUFFICIENT_SAMPLE" | "HARD_FPR_EXCEEDED" |
                       # "DETERMINISM_FAILURE" | "CONTRACT_VIOLATION" | "OTP_VERSION_MISMATCH"
  timestamp: String.t(),  # UTC ISO8601 "Z" (non-deterministic, allowed to vary)
  hard_fpr: float() | nil,          # top-level backward-compat
  no_drift_sample_size: integer() | nil,  # top-level backward-compat
  p0: %{
    runtime_contract_frozen: true,
    determinism_failures: integer(),
    contract_violations: integer(),
    hard_fpr_balanced: %{
      value: float() | nil,
      limit: 0.05,
      sample_size: integer(),
      passed: boolean()
    },
    no_drift_sample_min: %{
      value: integer(),
      limit: 200,
      passed: boolean()
    },
    canonical_json_version: String.t(),
    otp_version: String.t(),
    otp_version_match: %{
      runtime: String.t(),
      tool_versions: String.t(),
      passed: boolean()
    },
    rng_algorithm: "exsss"
  },
  soft_targets: %{
    soft_tpr_balanced: %{
      value: float() | nil,
      target: 0.9,
      warning: boolean()
    }
  }
}
```

---

## Bundle Exporter Integration

Modified `export_bundle/1` in `bundle_exporter.ex`:

```elixir
# New option
:validation_csv_path  # String.t() | nil (default nil)

# Behavior:
# nil  → S2 placeholder verdict (backward-compatible)
# path → S3 real gates verdict (overwrites placeholder)
```

The manifest is always generated AFTER all files including the final verdict.json,
so manifest SHA256 always reflects the final (real or placeholder) verdict content.

---

## CSV Fixtures

| File | NO_DRIFT | FP | FPR | DRIFT | TP | Expected |
|------|----------|----|-----|-------|----|---------|
| `pass_low_fpr.csv` | 200 | 0 | 0.0 | 50 | 50 | PASS |
| `pass_boundary_fpr.csv` | 200 | 10 | 0.050000000 | 50 | 50 | PASS (at limit) |
| `fail_high_fpr.csv` | 200 | 11 | 0.055000000 | 50 | 50 | HARD_FPR_EXCEEDED |
| `insufficient_sample.csv` | 100 | 0 | N/A | 50 | 50 | INSUFFICIENT_SAMPLE |
| `missing_column.csv` | — | — | — | — | — | :invalid_csv_schema |

---

## Tests Added

### quality_gates_test.exs (16 tests)

| Test | Assertion |
|------|-----------|
| `pass_low_fpr: 0 FP → FPR=0.0 → PASS` | verdict.passed=true, reason="PASS", FPR=0.0 |
| `pass_boundary: 10 FP → FPR=0.05 → PASS` | FPR exactly at limit passes |
| `fail_high_fpr: 11 FP → FPR=0.055 → FAIL` | verdict.passed=false, reason="HARD_FPR_EXCEEDED" |
| `insufficient_sample: N=100 → HARD FAIL` | reason="INSUFFICIENT_SAMPLE", hard_fpr=nil |
| `deterministic verdict for PASS case` | Same opts → same determinism-critical fields |
| `byte-identical canonical JSON serialization` | Same opts → same JSON bytes (excluding timestamp) |
| `missing validation_csv_path → error` | {:error, :missing_validation_csv_path} |
| `invalid CSV schema → error` | {:error, :invalid_csv_schema} |
| `nonexistent path → error` | {:error, {:csv_read_failed, _}} |
| `determinism_failures > 0 → DETERMINISM_FAILURE` | passed=false |
| `contract_violations > 0 → CONTRACT_VIOLATION` | passed=false |
| `p0 schema completeness` | All normative §7 keys present |
| `soft_targets schema` | soft_tpr_balanced keys present |
| `FPR rounded to 9dp (idempotent)` | round_to_9dp(fpr) == fpr |
| `TPR=1.0 → no warning` | warning=false |
| `FAIL rows excluded from computation` | In-memory CSV with FAIL rows: FPR still 0.0 |

### bundle_exporter_test.exs additions (5 tests)

| Test | Assertion |
|------|-----------|
| `with pass CSV → real PASS verdict` | passed=true, hard_fpr=0.0 |
| `with fail CSV → HARD_FPR_EXCEEDED verdict` | passed=false, reason="HARD_FPR_EXCEEDED" |
| `with insufficient sample → INSUFFICIENT_SAMPLE` | passed=false, reason="INSUFFICIENT_SAMPLE" |
| `manifest sha256 reflects real verdict bytes` | All manifest entries sha256 verified |
| `without csv → S2 placeholder (backward compat)` | passed=false, reason="GATES_NOT_EVALUATED" |

---

## Quality Gates

| Gate | Status |
|------|--------|
| `mix format` | ✅ PASS |
| `mix compile` (evidence modules) | ✅ PASS (0 errors in evidence files) |
| `mix test apps/app_ai_drift/test/ai_drift/evidence/` | ✅ **89 tests, 0 failures** |

---

## Constraints Verified

| Constraint | Status |
|------------|--------|
| Runtime detection logic unmodified | ✅ |
| Statistical Engine / QEVE / Trinity unmodified | ✅ |
| No new dependencies | ✅ |
| No HTTP endpoint | ✅ (offline only) |
| canonical_json rounding used for FPR comparison | ✅ |
| HARD_FPR comparison: `rounded_fpr <= 0.050000000` | ✅ |
| INSUFFICIENT_SAMPLE is HARD FAIL | ✅ |
| CSV parsing deterministic (locale-independent) | ✅ |
| Only PASS rows included in computation | ✅ |
| Manifest generated after final verdict.json | ✅ |
| S2 backward-compat preserved (no csv → placeholder) | ✅ |

---

## What Is NOT Implemented (S3 Scope Boundary)

- `scripts/ai_drift/quality_gate.sh` shell wrapper — S3 follow-up
- `check_invariants.py` CI script — S3 follow-up
- HTTP endpoint `POST /api/v1/drift/evidence` — post-S3
- Trinity config versioning — S4
- SEADF integration — S5–S7

---

## Next Step: S4

```
Working from docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md Section 5.

Implement Trinity config versioning:
  config/ai_drift/trinity_v1.0.0.exs
  config/ai_drift/CHANGELOG.md

Requirements:
  - Version-controlled Trinity configs
  - Config hash included in evidence bundles
  - CHANGELOG.md entry format: version → run_id
  - Enforce: no threshold change without evidence bundle
```

---

*S3 complete: 2026-02-18 | 9 files created/modified | 89 tests total, 0 failures | 0 constraint violations*
