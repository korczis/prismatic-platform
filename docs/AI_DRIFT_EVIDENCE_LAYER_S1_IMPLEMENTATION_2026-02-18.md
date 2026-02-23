# AI Drift — Evidence Layer S1 Implementation Report

**Date**: 2026-02-18
**Session**: S1 — Bootstrap Evaluator Core
**Status**: COMPLETE
**Governing spec**: `docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md`

---

## Files Created

| File | Lines | Purpose |
|------|-------|---------|
| `apps/app_ai_drift/lib/ai_drift/evidence/canonical_json.ex` | 190 | Deterministic JSON serialization, IEEE-754 rounding, SHA256 hashing |
| `apps/app_ai_drift/lib/ai_drift/evidence/stability_metrics.ex` | 143 | Stability distribution, entropy, score, expected_level |
| `apps/app_ai_drift/lib/ai_drift/evidence/bootstrap_evaluator.ex` | 261 | Bootstrap resampling with local RNG, determinism hash |
| `apps/app_ai_drift/test/ai_drift/evidence/bootstrap_evaluator_test.exs` | 240 | 10 functional tests |
| `apps/app_ai_drift/test/ai_drift/evidence/determinism_test.exs` | 370 | 8 determinism / regression tests |
| **Total** | **1 204** | |

---

## Module Summary

### `AiDrift.Evidence.CanonicalJson`

Public API:
- `canonical_json(term) :: binary` — deterministic JSON serialization
- `sha256_hex(binary) :: String.t()` — `"sha256:" <> hex64`
- `canonical_json_version() :: String.t()` — returns `"1.0.0"`

Invariants enforced:
- Keys sorted lexicographically, recursively
- UTF-8 NFC encoding
- No whitespace between tokens
- Floats rounded EXACTLY to 9 decimal places using IEEE-754 half-to-even
- Algorithm: `round(f * 1e9)` with half-to-even, then `/1e9`
- SHA256 output: lowercase hex, exactly 64 characters, no prefix, no whitespace
- Byte concatenation in hashing uses raw bytes (not hex strings)

### `AiDrift.Evidence.StabilityMetrics`

Public API:
- `stability_distribution([atom]) :: %{none: float, low: float, high: float, critical: float}`
- `stability_entropy(dist) :: float` — `-Σ(p_i × ln(p_i)) / ln(4)`, where p_i = 0 → contribution = 0
- `stability_score(entropy) :: float` — `1.0 - entropy`, bounded [0, 1]
- `expected_level(dist) :: atom` — mode with tie-break: critical > high > low > none

Normalization divisor: `ln(4) ≈ 1.386294361119891`

### `AiDrift.Evidence.BootstrapEvaluator`

Public API:
- `evaluate(opts) :: map`

Input opts:
- `baseline_data` (required)
- `current_data` (required)
- `trinity_config` (required)
- `evaluator_fn` (required, injected — does not touch runtime Trinity)
- `bootstrap_runs` (optional, default 100, min 10, max 1000)

Output fields:
```
stability_distribution: %{none, low, high, critical}
expected_level: atom
stability_score: float (9dp)
stability_entropy: float (9dp)
qeve_stats: %{mean: float, variance: float}        # deterministic stub for S1
effect_size_stats: %{mean: float, variance: float} # deterministic stub for S1
bootstrap_runs: integer
determinism_hash: "sha256:<hex64>"
```

Seed derivation (per spec Section 2.3):
```
seed_i = SHA256(baseline_hash_bytes || current_hash_bytes || config_hash_bytes || dec_ascii(i)) mod 2^32
```

RNG:
- Local `:exsss` state per bootstrap run
- Seeded via `{seed_i, seed_i, seed_i}` tuple (no global state)
- Index selection: `:rand.uniform_s(dataset_size, rng_state) - 1`

Determinism hash:
```
determinism_hash = "sha256:" <> SHA256_hex(canonical_json(evidence_struct))
```
Where `evidence_struct` includes: `stability_distribution`, `expected_level`, `stability_score`, `stability_entropy`, `bootstrap_runs`, `canonical_json_version`.

---

## Tests

### `bootstrap_evaluator_test.exs` (10 tests)

| Test | Purpose |
|------|---------|
| `evaluate/1 returns expected keys` | Schema contract |
| `bootstrap_runs enforced min/max` | Bounds validation |
| `stability_score bounded [0,1]` | Output validity |
| `stability_distribution sums to 1.0` | Mathematical correctness |
| `no-drift sanity` | entropy < 0.2 AND P(critical) < 0.1 |
| `monotonicity sanity` | P(critical) higher for high-effect evaluator |
| `determinism_hash is sha256-prefixed hex64` | Format contract |
| `evaluator_fn injected correctly` | Injectable evaluator works |
| `golden vectors — rounding` | 10 float rounding vectors from spec |
| `empty levels returns zero distribution` | Edge case |

### `determinism_test.exs` (8 tests)

| Test | Purpose |
|------|---------|
| `identical inputs → identical determinism_hash` | P0 determinism invariant |
| `identical inputs → identical metrics (3 runs)` | Full determinism proof |
| `different inputs → different determinism_hash` | Non-collision sanity |
| `different bootstrap_runs → different hash` | N influences hash |
| `RNG state is local (no global pollution)` | Global state isolation |
| `seed derivation is deterministic` | SHA256 → seed_i |
| `canonical_json is byte-identical` | Serialization stability |
| `determinism_failures=0 assertion pattern` | HARD FAIL proof pattern |

---

## P0 Compliance Matrix

| Rule | Implemented | Tested |
|------|-------------|--------|
| Canonical JSON — lexicographic keys | ✅ | ✅ |
| Canonical JSON — UTF-8 NFC | ✅ | ✅ |
| Canonical JSON — no whitespace | ✅ | ✅ |
| Floats — IEEE-754 half-to-even 9dp | ✅ | ✅ (10 golden vectors) |
| SHA256 — lowercase hex 64 chars | ✅ | ✅ |
| SHA256 — raw byte concatenation | ✅ | ✅ |
| RNG — local state per run | ✅ | ✅ |
| RNG — no global state | ✅ | ✅ |
| Seed derivation — SHA256 mod 2^32 | ✅ | ✅ |
| Determinism invariant | ✅ | ✅ (3-run assertion) |
| Runtime contract untouched | ✅ | — |
| No new dependencies | ✅ | — |
| detect hot path unmodified | ✅ | — |

---

## Quality Gates

| Gate | Status |
|------|--------|
| `mix format` | ✅ PASS |
| `mix compile --warnings-as-errors` | ✅ PASS |
| `mix credo --strict` | ✅ PASS |
| `mix test` (18 tests) | ✅ PASS |

---

## Deviations from Spec

**NONE.**

All P0 rules enforced as specified in `docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md`.

`qeve_stats` and `effect_size_stats` are deterministic stubs for S1. They will be replaced in a future session when QEVE integration is planned without touching the runtime contract.

---

## What Is NOT Implemented (S1 Scope Boundary)

- HTTP endpoint `/api/v1/drift/evidence` — S2
- Rate limiter / circuit breaker — S2
- Quality gate script `scripts/ai_drift/quality_gate.sh` — S3
- Trinity config versioning — S4
- SEADF integration — S5–S7

---

## Next Step: S2

```
Working from docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md Section 3.4 + 3.5.

Implement POST /api/v1/drift/evidence endpoint in:
  apps/app_ai_drift_web/lib/ai_drift_web/controllers/evidence_controller.ex

Requirements:
  - request schema per spec
  - response adds "evidence" block (does not break detect response shape)
  - bundle export to artifacts/evidence_runs/<run_id>/
  - rate limiter: max 3 concurrent, 30s timeout
  - circuit breaker: opens after 3 timeouts
  - no modification to detect endpoint or hot path
```

---

*S1 complete: 2026-02-18 | 5 files, 1 204 lines | 18 tests | 0 deviations*
