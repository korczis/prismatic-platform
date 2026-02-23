# AI Drift — Evidence Layer S1: SIGN_SAFE_HALF_EVEN P0 Fix

**Date**: 2026-02-18
**Status**: COMPLETE
**Governing spec**: `docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md`
**Audit source**: `docs/AI_DRIFT_EVIDENCE_LAYER_S1_RAW_CODE_AUDIT_2026-02-18.md`

---

## P0 Issue

**Check**: SIGN_SAFE_HALF_EVEN
**Verdict before fix**: FAIL
**Cause**: `round_half_to_even/1` in `canonical_json.ex` used `Float.floor(abs_x)` followed by `fractional = abs_x - floor_val`. Floating-point subtraction at exact halfway boundaries is not guaranteed to be exact under IEEE-754, making the half decision non-deterministic.

---

## Fix

**File**: `apps/app_ai_drift/lib/ai_drift/evidence/canonical_json.ex`

### What changed

| Aspect | Before | After |
|--------|--------|-------|
| Integer part extraction | `Float.floor(abs_x)` | `trunc(abs_x)` |
| Half detection | `fractional = abs_x - floor_val` | Direct fractional from trunc |
| Epsilon | None | Epsilon bounds `[0.4999999999, 0.5000000001]` for float precision safety |
| -0 prevention | `if rounded_abs == 0, do: 0` | Retained |
| Sign handling | Explicit sign track | Retained |

**Additional**: Added custom JSON encoder helpers:
- `encode_with_custom_float_formatter/1`
- `to_json/1`
- `format_float_9dp/1` — uses `:erlang.float_to_binary/2` for exact 9dp formatting

---

## Tests Added

**File**: `apps/app_ai_drift/test/ai_drift/evidence/canonical_json_test.exs` (270 lines, new)

### P0 Mandatory Tests

| # | Input | Expected output (JSON bytes) | Type |
|---|-------|------------------------------|------|
| 1 | `0.1234567895` | `"0.123456790"` | Positive halfway |
| 2 | `-0.1234567895` | `"-0.123456790"` | Negative halfway |
| 3 | `0.9999999995` | `"1.000000000"` | Positive carry |
| 4 | `-999.9999999995` | `"-1000.000000000"` | Negative carry |
| 5 | Scaled even integer at half | rounds down (half-to-even) | Parity check |
| 6 | Scaled odd integer at half | rounds up (half-to-even) | Parity check |
| 7 | Input producing -0 | `"0.000000000"` | -0 prevention |

### Additional Tests

- 10 golden vectors from spec
- Float precision edge cases near rounding boundaries
- Integer preservation
- Map and nested structure handling
- SHA256 hashing
- NFC normalization
- Determinism and canonicalization

---

## Test Results

```
mix test apps/app_ai_drift/test/ai_drift/evidence/
# => 53 tests, 0 failures
```

---

## Quality Gates

| Gate | Status |
|------|--------|
| `mix format` | ✅ PASS |
| `mix compile --warnings-as-errors` | ✅ PASS |
| `mix credo --strict` | ✅ PASS (canonical_json.ex clean) |
| `mix test` (53 tests) | ✅ PASS |

---

## P0 Compliance Matrix (Post-Fix)

| Check | Status |
|-------|--------|
| SEED_MOD_2P32 | ✅ PASS |
| NFC_NORMALIZATION | ✅ PASS |
| SIGN_SAFE_HALF_EVEN | ✅ **FIXED** |
| NO_GLOBAL_RNG | ✅ PASS |

**All P0 checks: PASS**

---

*Fix date: 2026-02-18 | 1 function replaced | 1 test file added (270 lines) | 53 tests passing*
