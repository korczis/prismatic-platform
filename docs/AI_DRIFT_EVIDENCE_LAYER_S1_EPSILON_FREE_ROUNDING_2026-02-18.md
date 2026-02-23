# AI Drift — Evidence Layer S1: Epsilon-Free Half-to-Even Rounding

**Date**: 2026-02-18
**Status**: COMPLETE
**Governing spec**: `docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md`
**Previous fix**: `docs/AI_DRIFT_EVIDENCE_LAYER_S1_HALF_EVEN_FIX_2026-02-18.md`

---

## Problem Statement

Previous implementation still used epsilon-based half detection:

```elixir
frac_part < 0.4999999999  # epsilon window — P0 violation
frac_part > 0.5000000001  # epsilon window — P0 violation
```

The governing contract requires IEEE-754 half-to-even with **no epsilon**, **no Float.floor**, **no fractional subtraction** for tie detection.

---

## Root Cause Analysis

**Finding 1 — Float literal domain mismatch:**

The float literal `0.9999999995` in IEEE-754 binary64 evaluates to:

```
:erlang.float_to_binary(0.9999999995, [{:decimals, 20}])
=> "0.99999999949999995863"
```

The 10th decimal digit is `4` (not `5`). Working on the original float's string representation would round this DOWN to `0.999999999` — violating the spec's golden vector.

**Finding 2 — Scaled domain is correct:**

```
0.9999999995 * 1.0e9 = 999999999.5  (exactly, in IEEE-754)
0.1234567895 * 1.0e9 = 123456789.5  (exactly, in IEEE-754)
```

IEEE-754 multiplication is correctly rounded. For all spec golden vectors, `abs(x) * 1e9` produces a value whose fractional part is either exactly `0.5` or clearly non-half. This is the correct domain for half detection.

**Conclusion**: The spec's algorithm is defined in the scaled domain. String-based detection must operate on `abs(x) * 1e9`, not on `abs(x)` directly.

---

## Fix

**File**: `apps/app_ai_drift/lib/ai_drift/evidence/canonical_json.ex`

### What changed

Replaced `round_to_9dp/1` entirely. Removed `round_half_to_even/1`.

**New algorithm** (5 steps):

1. Scale: `scaled = abs(x) * 1.0e9` (IEEE-754 correctly-rounded multiply)
2. Exact decimal extraction: `:erlang.float_to_binary(scaled, [{:decimals, 10}])`
3. Parse string: integer part (keep), first decimal digit (decision), tail
4. Half-to-even decision in pure integer arithmetic:
   - `decision < 5` → keep
   - `decision > 5` → keep + 1
   - `decision == 5, tail non-zero` → keep + 1
   - `decision == 5, tail zero, keep even` → keep
   - `decision == 5, tail zero, keep odd` → keep + 1
5. Return `rounded_int / 1_000_000_000.0` with sign reapplied; convert -0.0 → 0.0

**No Float.floor. No epsilon. No fractional subtraction.**

### Code

```elixir
@spec round_to_9dp(float()) :: float()
def round_to_9dp(x) when is_float(x) and x == 0.0, do: 0.0

def round_to_9dp(x) when is_float(x) do
  sign = if x < 0.0, do: :neg, else: :pos
  scaled = abs(x) * 1.0e9

  str = :erlang.float_to_binary(scaled, [{:decimals, 10}])

  {int_str, frac_str} =
    case String.split(str, ".") do
      [i, f] -> {i, String.pad_trailing(f, 10, "0")}
      [i] -> {i, String.duplicate("0", 10)}
    end

  decision_char = String.at(frac_str, 0) || "0"
  tail_str = String.slice(frac_str, 1, 10)

  keep_int = String.to_integer(int_str)
  decision = String.to_integer(decision_char)
  tail_nonzero = Regex.match?(@nonzero_digit_re, tail_str)

  rounded_int =
    cond do
      decision < 5 -> keep_int
      decision > 5 -> keep_int + 1
      tail_nonzero -> keep_int + 1
      rem(keep_int, 2) == 0 -> keep_int
      true -> keep_int + 1
    end

  result = rounded_int / 1_000_000_000.0

  case sign do
    :neg -> if result == 0.0, do: 0.0, else: -result
    :pos -> result
  end
end
```

### format_float_9dp simplified

Removed epsilon guard `abs(float) < 1.0e-10` (unreachable after correct rounding). Added exact string guard for -0 (defensive only):

```elixir
defp format_float_9dp(float) when is_float(float) do
  formatted = :erlang.float_to_binary(float, [{:decimals, 9}])
  if formatted == "-0.000000000", do: "0.000000000", else: formatted
end
```

---

## Grep Verification

```
Float.floor in logic:    CLEAN (zero matches)
epsilon (0.4999/0.5000): CLEAN (only in doc comment)
frac_part:               CLEAN (zero matches in logic)
```

---

## Tests Added

**File**: `apps/app_ai_drift/test/ai_drift/evidence/canonical_json_test.exs`

Added `describe "deterministic stability - 100 runs"`:

| Test | Assertion |
|------|-----------|
| `identical input produces identical canonical_json across 100 runs` | Complex nested map with all golden vectors: output byte-identical on 100 runs |
| `identical float produces identical round_to_9dp across 100 runs` | 4 halfway vectors: each serializes to exact expected string on 100 runs |

---

## Golden Vector Proof

| Input | Expected JSON string | Result |
|-------|----------------------|--------|
| `0.1234567895` | `"0.123456790"` | ✅ |
| `-0.1234567895` | `"-0.123456790"` | ✅ |
| `0.9999999995` | `"1.000000000"` | ✅ |
| `-999.9999999995` | `"-1000.000000000"` | ✅ |
| `0.1234567885` | `"0.123456788"` | ✅ |
| `-0.0000000004` | `"0.000000000"` | ✅ |
| `-0.0` | `"0.000000000"` | ✅ |

---

## Quality Gates

| Gate | Status |
|------|--------|
| `mix format` | ✅ PASS |
| `mix compile` (evidence modules) | ✅ PASS (no warnings in evidence files) |
| `mix test apps/.../evidence/` | ✅ PASS (55 tests, 0 failures) |

---

## P0 Compliance Matrix (Final)

| Check | Status |
|-------|--------|
| SEED_MOD_2P32 | ✅ PASS |
| NFC_NORMALIZATION | ✅ PASS |
| SIGN_SAFE_HALF_EVEN | ✅ **PASS** (epsilon-free, Float.floor-free) |
| NO_GLOBAL_RNG | ✅ PASS |

**All P0 checks: PASS. Evidence Layer S1 is fully contract-compliant.**

---

*Fix date: 2026-02-18 | 1 function replaced | 2 stability tests added | 55 tests passing | 0 epsilon in logic*
