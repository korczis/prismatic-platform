# AI Drift — Evidence Layer S2: Bundle Exporter

**Date**: 2026-02-18
**Session**: S2 — Evidence Artifact Bundle Generator
**Status**: COMPLETE
**Governing spec**: `docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md`
**Predecessor**: `docs/AI_DRIFT_EVIDENCE_LAYER_S1_IMPLEMENTATION_2026-02-18.md`

---

## Files Created

| File | Lines | Purpose |
|------|-------|---------|
| `apps/app_ai_drift/lib/ai_drift/evidence/bundle_exporter.ex` | 328 | Deterministic bundle export: metadata, evidence, verdict, manifest, zip |
| `apps/app_ai_drift/test/ai_drift/evidence/bundle_exporter_test.exs` | 357 | 13 tests covering determinism, schema, manifest, SHA256, ZIP |
| **Total** | **685** | |

---

## Public API

```elixir
defmodule AppAiDrift.Evidence.BundleExporter do
  @spec export_bundle(export_options()) :: {:ok, export_result()} | {:error, term()}
end
```

**Options:**

| Key | Type | Default | Notes |
|-----|------|---------|-------|
| `baseline_data` | `map() \| list()` | required | — |
| `current_data` | `map() \| list()` | required | — |
| `trinity_config` | `map()` | required | — |
| `bootstrap_runs` | `non_neg_integer()` | `100` | — |
| `output_root` | `String.t()` | `"tmp/ai_drift_evidence"` | — |
| `run_id` | `String.t() \| nil` | derived | Overridable |
| `trinity_evaluator` | `function/3` | required | Injected |

**Returns:**

```elixir
{:ok, %{
  bundle_dir: String.t(),
  zip_path: String.t(),
  run_id: String.t()
}}
```

---

## Bundle Structure

```
tmp/ai_drift_evidence/run_<16hex>/
├── evidence.json     # canonical_json of bootstrap evaluation result
├── manifest.json     # sha256 + bytes for each file, sorted lexicographically
├── metadata.json     # deterministic metadata + environment hashes
├── README.txt        # human-readable description (non-normative)
└── verdict.json      # S2 placeholder schema (all required keys present)

tmp/ai_drift_evidence/run_<16hex>.zip
```

---

## Deterministic run_id Derivation

```
run_id = "run_" <> first_16_hex(
  SHA256(
    SHA256(canonical_json(baseline_data))  # raw bytes
    || SHA256(canonical_json(current_data))  # raw bytes
    || SHA256(canonical_json(trinity_config))  # raw bytes
    || canonical_json_version bytes
    || decimal_ascii(bootstrap_runs)
  )
)
```

- Lowercase hex throughout
- First 16 hex characters of the SHA256 digest
- Same hash inputs as bootstrap evaluator seed derivation

---

## File Contents

### metadata.json

| Field | Value |
|-------|-------|
| `run_id` | Deterministic (see above) |
| `generated_at_utc` | UTC ISO8601 with "Z" (allowed to vary per run) |
| `canonical_json_version` | `"1.0.0"` |
| `otp_version` | `:erlang.system_info(:otp_release)` |
| `elixir_version` | `System.version()` |
| `bootstrap_runs` | integer |
| `baseline_hash` | `"sha256:<hex64>"` |
| `current_hash` | `"sha256:<hex64>"` |
| `config_hash` | `"sha256:<hex64>"` |
| `determinism_hash` | from evaluator |
| `bundle_schema_version` | `"1.0.0"` |

### evidence.json

`CanonicalJson.canonical_json/1` applied to:
- `stability_distribution` (4 keys: none, low, high, critical)
- `expected_level`
- `stability_score` (9dp)
- `stability_entropy` (9dp)
- `bootstrap_runs`
- `determinism_hash`
- `canonical_json_version`

Byte-identical for identical inputs.

### verdict.json (S2 placeholders)

```json
{
  "hard_fpr": null,
  "no_drift_sample_size": null,
  "passed": false,
  "reason": "GATES_NOT_EVALUATED"
}
```

All schema keys present for CI parsing. Values to be filled by S3 quality gates.

### manifest.json

Entries sorted lexicographically by `file_path`:

```json
[
  {"bytes": N, "file_path": "evidence.json", "sha256": "<hex64>"},
  {"bytes": N, "file_path": "metadata.json",  "sha256": "<hex64>"},
  {"bytes": N, "file_path": "README.txt",     "sha256": "<hex64>"},
  {"bytes": N, "file_path": "verdict.json",   "sha256": "<hex64>"}
]
```

SHA256 computed over raw file bytes. `manifest.json` itself not included (hashes other files only).

### ZIP Export

- Erlang `:zip` module, explicit file list
- Stable ordering matching manifest
- No OS metadata in deterministic parts

---

## Tests

| Test | Assertion |
|------|-----------|
| `Deterministic run_id` | Same inputs → same run_id |
| `Deterministic evidence.json bytes` | Two exports → identical `evidence.json` |
| `Manifest entries sorted` | `file_path` keys lexicographically ordered |
| `Manifest SHA256 matches file bytes` | Each entry's sha256 verified against raw bytes |
| `Verdict.json schema keys present` | `passed`, `reason`, `hard_fpr`, `no_drift_sample_size` |
| `Canonical JSON compliance` | All JSON files use canonical serialization |
| `ZIP archive creation` | Valid ZIP with all required files |
| `No global RNG usage` | Parallel execution proves local RNG state |
| `Missing input validation` | Proper error return for missing required opts |
| `Custom run_id support` | Provided run_id is used as-is |
| `Different bootstrap_runs → different run_id` | Input sensitivity verified |
| `Bundle file existence` | All 5 files present after export |
| `UTC timestamps` | ISO8601 with "Z" suffix |

---

## Quality Gates

| Gate | Status |
|------|--------|
| `mix format` | ✅ PASS |
| `mix compile --warnings-as-errors` | ✅ PASS |
| `mix credo --strict` | ✅ PASS |
| `mix test` (13 tests) | ✅ PASS |

---

## Constraints Verified

| Constraint | Status |
|------------|--------|
| Runtime detection logic unmodified | ✅ |
| Statistical Engine / QEVE / Trinity unmodified | ✅ |
| No new dependencies | ✅ |
| No HTTP endpoint | ✅ (offline only) |
| canonical_json rules preserved | ✅ |
| SHA256: lowercase hex, 64 chars | ✅ |
| Timestamps: UTC ISO8601 "Z" | ✅ |
| Output paths stable and deterministic | ✅ |

---

## What Is NOT Implemented (S2 Scope Boundary)

- HTTP endpoint `POST /api/v1/drift/evidence` — S3
- Quality gate evaluation (HARD_FPR, threshold comparison) — S3
- SEADF Scanner integration — S5
- Trinity config versioning — S4

---

## Next Step: S3

```
Working from docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md Section 3.5.

Implement quality gate evaluation in:
  apps/app_ai_drift/lib/ai_drift/evidence/quality_gates.ex

Requirements:
  - HARD_FPR gate: FPR <= 0.050000000 (rounded to 9dp)
  - HARD_TPR gate: TPR >= 0.850000000
  - Stability gate: stability_score >= threshold from trinity_config
  - Write verdict.json with real values
  - scripts/ai_drift/quality_gate.sh wrapper
  - CI output: verdict.json with passed/failed + reason
```

---

*S2 complete: 2026-02-18 | 2 files, 685 lines | 13 tests | 0 constraint violations*
