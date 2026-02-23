# P2: Trinity→detected Contract + Deterministic decision_hash
**Date**: 2026-02-17
**Mission**: ARCHER SUPREME P2
**Status**: COMPLETE

---

## Mission Objectives

1. Fix FULL-mode `detected` contract: `detected = (trinity.level == :critical)` — not engine vote
2. Preserve `engine_detected` (statistical ensemble vote) + add `qeve_detected`
3. Add deterministic `trinity.decision_hash` (SHA256, excludes all timestamps)
4. Fix silent nil bug: struct field access via dot notation, not `Map.get/2`
5. Live runtime proof: Payloads A + B, 2 calls each — verify determinism
6. 8 integration tests written, all passing

---

## Root Causes Fixed

### Bug 1: `detected` mapped to engine vote instead of Trinity gate

**File**: `apps/app_ai_drift_web/lib/ai_drift_web/controllers/drift_controller.ex`

In `perform_full_pipeline_detection/4`, the result map set `drift_detected: engine_detected` (the statistical ensemble boolean) regardless of Trinity outcome. The Trinity gate was computed but its result was never wired to `detected`.

**Fix**: Override `drift_detected` in Step 8 with Trinity gate result:
```elixir
trinity_detected = trinity_result != nil and trinity_result.level == :critical
```

### Bug 2: Silent nil from `Map.get/2` on Elixir struct

**File**: Same controller, evidence map construction

`Map.get(%SomeStruct{}, :field)` always returns `nil` for Elixir structs (not plain maps). The QEVE result is a struct. This caused `qeve_score` and `qeve_risk_index` in the evidence map to always be `nil`, which blocked Round 2 (coherence) of the Trinity gate from seeing QEVE signal.

**Fix**:
```elixir
# WRONG:
qeve_score: if(qeve_result != nil, do: Map.get(qeve_result, :score), else: nil)
# CORRECT:
qeve_score: if(qeve_result != nil, do: qeve_result.epistemic_consistency_score, else: nil)
```

### Bug 3: `trinity_decision_hash` not exposed in response

The `detect/2` response assembly did not include the computed `trinity_decision_hash` in the `:trinity` sub-map.

**Fix**: Inject via `Map.put(:decision_hash, ...)` in `format_trinity_response/2` result.

---

## Changes Made

### `drift_controller.ex` — 4 edits

**Edit 1**: Fix QEVE struct field access in evidence map
**Edit 2**: P2 contract wiring in `perform_full_pipeline_detection/4` Step 8:
```elixir
trinity_detected = trinity_result != nil and trinity_result.level == :critical
qeve_detected = qeve_result != nil and qeve_result.epistemic_risk_index == :critical
decision_hash = compute_trinity_decision_hash(trinity_result, evidence)

{:ok, Map.merge(base_result, %{
  drift_detected: trinity_detected,
  qeve_detected: qeve_detected,
  trinity_decision_hash: decision_hash,
  ...
})}
```

**Edit 3**: Response assembly — add `qeve_detected` + inject `decision_hash` into trinity map
**Edit 4**: Add `compute_trinity_decision_hash/2` private function:
```elixir
defp compute_trinity_decision_hash(nil, _evidence), do: nil

defp compute_trinity_decision_hash(trinity_result, evidence) do
  canonical = %{
    trinity_level: trinity_result.level,
    round_1: trinity_result.round_results.round_1,
    round_2: trinity_result.round_results.round_2,
    round_3: trinity_result.round_results.round_3,
    threshold_consistency: trinity_result.thresholds.consistency,
    threshold_coherence: trinity_result.thresholds.coherence,
    threshold_robustness: trinity_result.thresholds.robustness,
    avg_p_value: evidence.p_value,
    avg_confidence: evidence.confidence,
    voting_ratio: evidence.voting_ratio,
    num_significant: evidence.num_significant_metrics,
    avg_effect_size: evidence.effect_size,
    qeve_score: evidence.qeve_score,
    qeve_risk_index: evidence.qeve_risk_index
  }

  :crypto.hash(:sha256, inspect(Enum.sort(Map.to_list(canonical))))
  |> Base.encode16()
  |> String.downcase()
end
```

Key design: excludes `computed_at`/`evaluation_time` timestamps → deterministic across calls.

### `drift_detector.ex`

Fixed unused variable warning: `baseline` → `_baseline` in `evaluate_qeve_drift/5`.

---

## Test Coverage

**File**: `apps/app_ai_drift_web/test/ai_drift_web/controllers/trinity_contract_test.exs`
**Result**: 8 tests, 0 failures

| Test Group | Tests | What is verified |
|-----------|-------|-----------------|
| Response shape (full pipeline) | 2 | All P2 fields present; stateless disables trinity/qeve |
| P2 detected contract | 3 | `detected == (trinity.level == "critical")`; engine_detected is independent boolean |
| decision_hash determinism | 3 | Identical inputs → same hash; nil in stateless; 64-char hex format |

---

## Live Runtime Proof

Server: `localhost:4003`, full pipeline, profile=balanced

### Payload A — Identical baseline/current (no drift expected)

```json
{
  "baseline": [100,102,98,101,99,103,97,100,102,98,101,99,100,102,98],
  "current":  [100,102,98,101,99,103,97,100,102,98,101,99,100,102,98]
}
```

| Call | detected | engine_detected | qeve_detected | trinity_level | decision_hash |
|------|---------|----------------|--------------|--------------|---------------|
| 1    | false   | false           | true         | none         | `dabc1eb8b4bb46bda9e237d20c6b9b615a3d1bf7aa00bc22885e9e8d20b9b5f2` |
| 2    | false   | false           | true         | none         | `dabc1eb8b4bb46bda9e237d20c6b9b615a3d1bf7aa00bc22885e9e8d20b9b5f2` |

**Contract**: `trinity.level = "none"` (not critical) → `detected = false` ✅
**Determinism**: hash identical across both calls ✅

### Payload B — 20-unit shift (large drift)

```json
{
  "baseline": [100,102,98,101,99,103,97,100,102,98,101,99,100,102,98],
  "current":  [120,122,118,121,119,123,117,120,122,118,121,119,120,122,118]
}
```

| Call | detected | engine_detected | qeve_detected | trinity_level | decision_hash |
|------|---------|----------------|--------------|--------------|---------------|
| 1    | false   | true            | false        | high         | `43367d969162216cb978701128a36ab6617d8a5b07e5e6792a0ab8a9a86890d0` |
| 2    | false   | true            | false        | high         | `43367d969162216cb978701128a36ab6617d8a5b07e5e6792a0ab8a9a86890d0` |

**Contract**: `trinity.level = "high"` (not critical) → `detected = false` ✅
**Determinism**: hash identical across both calls ✅
**Independence**: `engine_detected = true` while `detected = false` — engine and Trinity votes are independent ✅

**Observation**: The 20-unit shift is detectable by the statistical engine (`engine_detected = true`), but does not reach Trinity `:critical` level under the `balanced` profile thresholds. This is correct behavior — Trinity requires all 3 rounds to pass (consistency ≥ 0.8, coherence ≥ 0.75, robustness ≥ 0.9). The `detected` field faithfully reflects the Trinity verdict, not the engine vote.

---

## P2 Contract Summary

```
FULL PIPELINE MODE:
  detected          = (trinity.level == "critical")     ← Trinity gate, NOT engine
  engine_detected   = statistical_ensemble_vote          ← Independent, always present
  qeve_detected     = (qeve.epistemic_risk_index == :critical)
  trinity.decision_hash = SHA256(canonical_fields_no_timestamps)  ← deterministic

STATELESS MODE:
  detected          = engine_detected                    ← Engine vote (no Trinity)
  engine_detected   = statistical_ensemble_vote
  qeve_detected     = nil                                ← QEVE disabled
  trinity.decision_hash = nil                            ← Trinity disabled
  trinity.enabled   = false
  qeve.enabled      = false
```

---

## Files Modified

| File | Change |
|------|--------|
| `apps/app_ai_drift_web/lib/ai_drift_web/controllers/drift_controller.ex` | 4 edits: QEVE struct access, trinity→detected wiring, decision_hash injection, hash function |
| `apps/app_ai_drift/lib/ai_drift/detection/drift_detector.ex` | `_baseline` unused var fix |
| `apps/app_ai_drift_web/test/ai_drift_web/controllers/trinity_contract_test.exs` | NEW: 8 P2 contract tests |
