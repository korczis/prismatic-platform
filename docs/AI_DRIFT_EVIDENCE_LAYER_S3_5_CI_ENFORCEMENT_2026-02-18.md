# AI Drift — Evidence Layer S3.5: CI Enforcement

**Date**: 2026-02-18
**Session**: S3.5 — CI Enforcement
**Status**: COMPLETE
**Governing spec**: `docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md`
**Predecessor**: `docs/AI_DRIFT_EVIDENCE_LAYER_S3_QUALITY_GATES_2026-02-18.md`

---

## Files Created / Modified

| File | Lines | Status | Purpose |
|------|-------|--------|---------|
| `apps/app_ai_drift/lib/mix/tasks/ai_drift.gates.ex` | 333 | CREATED | CI enforcement Mix task |
| `.gitlab-ci/ultra-quality.yml` | +25 | MODIFIED | Added `quality:ai-drift-gates` blocking job |

---

## Mix Task: `mix ai_drift.gates`

### Purpose

CI enforcement entrypoint for AI Drift evidence layer. Evaluates P0 quality gates offline (no network, no DB, no runtime server) and exits non-zero if any gate fails, blocking CI merge.

### Usage

```bash
# Default (uses pass_boundary_fpr.csv CI baseline fixture)
mix ai_drift.gates

# Custom CSV + output path
mix ai_drift.gates \
  --csv apps/app_ai_drift/test/support/fixtures/ai_drift/pass_boundary_fpr.csv \
  --out tmp/ai_drift_ci/verdict.json

# With OTP version enforcement
mix ai_drift.gates \
  --csv path/to/labeled.csv \
  --out tmp/ai_drift_ci/verdict.json \
  --otp-from-tool-versions
```

### Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `--csv` | string | `pass_boundary_fpr.csv` | Path to labeled validation CSV |
| `--out` | string | `tmp/ai_drift_ci/verdict.json` | Path to write verdict.json |
| `--otp-from-tool-versions` | boolean | false | Read OTP version from `.tool-versions` and enforce match |
| `--determinism-failures` | integer | 0 | Override determinism_failures count |
| `--contract-violations` | integer | 0 | Override contract_violations count |

### Exit Codes

| Code | Meaning |
|------|---------|
| `0` | All P0 gates PASS — merge unblocked |
| `1` | One or more P0 gates FAILED (`verdict.passed == false`) |
| `2` | Invalid verdict schema or CSV error |
| `3` | File I/O error (cannot write verdict.json) |

### Schema Validation

After evaluation, validates all required P0 keys are present in verdict.json:

**Root keys**: `passed`, `reason`, `p0`

**p0 keys**: `runtime_contract_frozen`, `determinism_failures`, `contract_violations`, `hard_fpr_balanced`, `no_drift_sample_min`, `canonical_json_version`, `otp_version`, `rng_algorithm`

**hard_fpr_balanced sub-keys**: `value`, `limit`, `sample_size`, `passed`

**no_drift_sample_min sub-keys**: `value`, `limit`, `passed`

### Gate Summary Output

```
── P0 Gate Summary ─────────────────────────────────
  PASS  runtime_contract_frozen
  PASS  determinism_failures == 0
  PASS  contract_violations == 0
  PASS  HARD_FPR <= 0.050000000  (value=0.050000000)
  PASS  NO_DRIFT sample >= 200   (value=200)
────────────────────────────────────────────────────
  passed: true  reason: PASS

✓ All P0 gates PASS — merge unblocked
```

---

## OTP Version Detection

`.tool-versions` contains:
```
erlang 28.1
```

The task reads major version only: `"28.1" → "28"` (matching `:erlang.system_info(:otp_release)`).

When `--otp-from-tool-versions` is passed, `otp_version_match.passed` is verified and a mismatch blocks with `OTP_VERSION_MISMATCH`.

---

## CI Job: `quality:ai-drift-gates`

### Job Definition (`.gitlab-ci/ultra-quality.yml`)

```yaml
quality:ai-drift-gates:
  stage: quality
  extends: .ultra_quality_base
  variables:
    AI_DRIFT_CSV: "apps/app_ai_drift/test/support/fixtures/ai_drift/pass_boundary_fpr.csv"
    AI_DRIFT_VERDICT: "tmp/ai_drift_ci/verdict.json"
  script:
    - mix ai_drift.gates --csv "$AI_DRIFT_CSV" --out "$AI_DRIFT_VERDICT" --otp-from-tool-versions
  artifacts:
    paths:
      - tmp/ai_drift_ci/verdict.json
    expire_in: 90 days
    when: always
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'
    - if: '$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH'
    - if: '$CI_PIPELINE_SOURCE == "schedule"'
  allow_failure: false
  timeout: 5 minutes
```

### Properties

| Property | Value |
|----------|-------|
| Stage | `quality` |
| Blocking | **YES** (`allow_failure: false`) |
| Triggers | MR events, default branch commits, scheduled pipelines |
| Artifact | `tmp/ai_drift_ci/verdict.json` (90 days retention) |
| Offline | Yes (no DB, no network, no server) |
| Time | ≤5 minutes |

---

## Proof: Pass / Fail Verification

### PASS — `pass_boundary_fpr.csv` (FPR exactly at limit)

```
$ mix ai_drift.gates \
    --csv apps/app_ai_drift/test/support/fixtures/ai_drift/pass_boundary_fpr.csv \
    --out tmp/ai_drift_ci/verdict.json

── P0 Gate Summary ─────────────────────────────────
  PASS  runtime_contract_frozen
  PASS  determinism_failures == 0
  PASS  contract_violations == 0
  PASS  HARD_FPR <= 0.050000000  (value=0.050000000)
  PASS  NO_DRIFT sample >= 200   (value=200)
────────────────────────────────────────────────────
  passed: true  reason: PASS

✓ All P0 gates PASS — merge unblocked
EXIT: 0
```

**verdict.json (canonical)**:
```json
{"hard_fpr":0.050000000,"no_drift_sample_size":200,"p0":{...,"hard_fpr_balanced":{"limit":0.050000000,"passed":true,"sample_size":200,"value":0.050000000},...},"passed":true,"reason":"PASS",...}
```

### FAIL — `fail_high_fpr.csv` (FPR=0.055 > 0.05)

```
$ mix ai_drift.gates \
    --csv apps/app_ai_drift/test/support/fixtures/ai_drift/fail_high_fpr.csv \
    --out tmp/ai_drift_ci/verdict_fail.json

── P0 Gate Summary ─────────────────────────────────
  PASS  runtime_contract_frozen
  PASS  determinism_failures == 0
  PASS  contract_violations == 0
  FAIL  HARD_FPR <= 0.050000000  (value=0.055000000)
  PASS  NO_DRIFT sample >= 200   (value=200)
────────────────────────────────────────────────────
  passed: false  reason: HARD_FPR_EXCEEDED

✗ HARD FAIL: HARD_FPR_EXCEEDED — merge BLOCKED
EXIT: 1
```

---

## CI Detection

| Parameter | Value |
|-----------|-------|
| CI System | GitLab CI (`.gitlab-ci.yml`) |
| Stages | `.pre, quality, test, build, deploy, verify, audit` |
| Job Stage | `quality` |
| OTP (`.tool-versions`) | `erlang 28.1` → release `"28"` |
| Runtime OTP | `28` (`:erlang.system_info(:otp_release)`) |
| OTP match | `true` |

---

## Constraints Verified

| Constraint | Status |
|------------|--------|
| No DB connections | ✅ (offline-only Mix task) |
| No network | ✅ (no HTTP calls) |
| No running server | ✅ |
| Deterministic evaluation | ✅ (same CSV → same verdict bytes) |
| Non-bypassable in CI | ✅ (`allow_failure: false`) |
| Artifact uploaded on failure | ✅ (`when: always`) |
| Schema validated before exit | ✅ (exit 2 on missing keys) |
| Canonical JSON serialization | ✅ (CanonicalJson.canonical_json/1) |

---

## What Is NOT Implemented (S3.5 Scope Boundary)

- Shell wrapper `scripts/ai_drift/quality_gate.sh` — post-S3.5
- `check_invariants.py` CI script — post-S3.5
- HTTP endpoint `POST /api/v1/drift/evidence` — post-S3.5
- Trinity config versioning — S4
- SEADF integration — S5–S7

---

## Next Step: S4 — Trinity Config Versioning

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

*S3.5 complete: 2026-02-18 | 2 files created/modified | Exit 0 on PASS, Exit 1 on HARD FAIL verified | 0 constraint violations*
