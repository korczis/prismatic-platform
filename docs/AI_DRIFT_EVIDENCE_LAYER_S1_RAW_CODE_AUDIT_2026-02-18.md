# AI Drift — Evidence Layer S1 Raw Code Extraction Audit

**Date**: 2026-02-18
**Method**: Raw code extraction + grep proof. No narrative. No speculation.
**Governing spec**: `docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md`

---

## STEP 1 — Code Excerpts (RAW)

### A) Seed Derivation

**File**: `apps/app_ai_drift/lib/ai_drift/evidence/bootstrap_evaluator.ex`

**Lines 150–157** — seed_input building:
```elixir
seeds =
  Enum.map(0..(config.bootstrap_runs - 1), fn i ->
    # Concatenate: baseline_hash || current_hash || config_hash || to_string(i)
    seed_input = baseline_hash <> current_hash <> config_hash <> Integer.to_string(i)

    # SHA256 and convert to u32
    hash_bytes = :crypto.hash(:sha256, seed_input)
    sha256_to_u32(hash_bytes)
  end)
```

**Lines 164–167** — SHA256 → u32 dispatch:
```elixir
defp sha256_to_u32(hash_bytes) when is_binary(hash_bytes) and byte_size(hash_bytes) == 32 do
  # Interpret full 256-bit hash as unsigned big-endian integer, then mod 2^32
  sha256_to_u32_mod(hash_bytes)
end
```

**Lines 171–176** — modulo 2^32 over full 256-bit digest:
```elixir
def sha256_to_u32_mod(hash_bytes) when is_binary(hash_bytes) and byte_size(hash_bytes) == 32 do
  # Convert full 256-bit hash to unsigned integer
  full_int = :binary.decode_unsigned(hash_bytes, :big)
  # Take modulo 2^32
  rem(full_int, 4_294_967_296)
end
```

---

### B) NFC Normalization

**File**: `apps/app_ai_drift/lib/ai_drift/evidence/canonical_json.ex`

**Lines 87–90** — normalize_nfc function:
```elixir
defp normalize_nfc(string) when is_binary(string) do
  # Use Erlang's :unicode module for NFC normalization
  :unicode.characters_to_nfc_binary(string)
end
```

**Lines 63–68** — applied to map keys:
```elixir
defp prepare_term(map) when is_map(map) do
  Map.new(map, fn {k, v} ->
    # NFC normalize the key string
    {normalize_nfc(to_string(k)), prepare_term(v)}
  end)
end
```

**Line 80** — applied to string values:
```elixir
defp prepare_term(string) when is_binary(string), do: normalize_nfc(string)
```

**Line 84** — applied to atom-to-string path:
```elixir
defp prepare_term(atom) when is_atom(atom), do: normalize_nfc(to_string(atom))
```

---

### C) Rounding

**File**: `apps/app_ai_drift/lib/ai_drift/evidence/canonical_json.ex`

**Lines 131–140** — round_to_9dp:
```elixir
def round_to_9dp(float) when is_float(float) do
  # Scale to 9 decimal places
  scaled = float * 1.0e9

  # Apply IEEE-754 half-to-even rounding
  rounded = round_half_to_even(scaled)

  # Scale back
  rounded / 1.0e9
end
```

**Lines 142–175** — round_half_to_even (sign handling visible, but uses Float.floor + fractional):
```elixir
defp round_half_to_even(x) do
  if x == 0.0 do
    0
  else
    abs_x = abs(x)
    sign = if x < 0, do: -1, else: 1

    floor_val = Float.floor(abs_x)      # <-- Float.floor on abs value
    fractional = abs_x - floor_val      # <-- fractional comparison

    rounded_abs = cond do
      fractional < 0.5 -> trunc(floor_val)
      fractional > 0.5 -> trunc(floor_val) + 1
      true ->
        floor_int = trunc(floor_val)
        if rem(floor_int, 2) == 0, do: floor_int, else: floor_int + 1
    end

    if rounded_abs == 0, do: 0, else: sign * rounded_abs
  end
end
```

**Sign handling**: explicit (lines 147–148) — sign tracked and applied.
**-0 prevention**: `if rounded_abs == 0, do: 0` (line 174).
**Issue**: `Float.floor(abs_x) + fractional comparison` approach is present.

---

### D) RNG

**File**: `apps/app_ai_drift/lib/ai_drift/evidence/bootstrap_evaluator.ex`

**Lines 189–190** — local RNG init:
```elixir
# Initialize local RNG state with :exsss algorithm
rng_state = :rand.seed(:exsss, {seed, seed, seed})
```

**Lines 213–215** — stateful sampling:
```elixir
{index, new_state} = :rand.uniform_s(size, state)
# uniform_s returns 1-based index
sample = elem(array, index - 1)
```

---

## STEP 2 — Grep Proofs (RAW)

**1) Seed derivation — full 256-bit modulo:**
```
apps/app_ai_drift/lib/ai_drift/evidence/bootstrap_evaluator.ex
157:        sha256_to_u32(hash_bytes)
164:  defp sha256_to_u32(hash_bytes) when is_binary(hash_bytes) and byte_size(hash_bytes) == 32 do
166:    sha256_to_u32_mod(hash_bytes)
171:  def sha256_to_u32_mod(hash_bytes) when is_binary(hash_bytes) and byte_size(hash_bytes) == 32 do
173:    full_int = :binary.decode_unsigned(hash_bytes, :big)
175:    rem(full_int, 4_294_967_296)
```

**2) NFC normalization:**
```
apps/app_ai_drift/lib/ai_drift/evidence/canonical_json.ex
89:    :unicode.characters_to_nfc_binary(string)
```

**3) Rounding — Float.floor + fractional present:**
```
apps/app_ai_drift/lib/ai_drift/evidence/canonical_json.ex
136:    rounded = round_half_to_even(scaled)
142:  defp round_half_to_even(x) do
151:      floor_val = Float.floor(abs_x)
152:      fractional = abs_x - floor_val
156:        fractional < 0.5 ->
159:        fractional > 0.5 ->
```

**4) Global RNG (`:rand.uniform/1` calls in evidence path):**
```
(no output — zero matches)
```

**5) Stateful RNG (`:rand.uniform_s/2` calls):**
```
apps/app_ai_drift/lib/ai_drift/evidence/bootstrap_evaluator.ex:213:
    {index, new_state} = :rand.uniform_s(size, state)
```

---

## STEP 3 — Minimal Deterministic Verdict

| Check | Result |
|-------|--------|
| SEED_MOD_2P32 | **PASS** |
| NFC_NORMALIZATION | **PASS** |
| SIGN_SAFE_HALF_EVEN | **FAIL** |
| NO_GLOBAL_RNG | **PASS** |

---

## FAIL Detail — SIGN_SAFE_HALF_EVEN

**Cause**: `round_half_to_even` at lines 151–152 uses `Float.floor(abs_x)` and `fractional = abs_x - floor_val`. Floating-point subtraction at exact halfway boundaries is not guaranteed to be exact, violating the contract.

**Minimal patch plan (max 10 lines):**

```
1. In canonical_json.ex, replace round_half_to_even/1:
2.   scaled_int = trunc(x)           -- integer truncation, no Float.floor
3.   remainder = x - scaled_int      -- remainder for halfway detection only
4.   abs_remainder = abs(remainder)
5.   if abs_remainder < 0.5:  return scaled_int
6.   if abs_remainder > 0.5:  return scaled_int + sign(remainder)
7.   if abs_remainder == 0.5: half-even on scaled_int (rem(scaled_int, 2) == 0 -> keep, else +sign)
8.   Add sign guard: result 0 -> return 0 (not -0)
9.   Add tests: -0.5-scale, -1.5-scale, 0.9999999995, -999.9999999995
```

**Required action**: Fix `round_half_to_even` + add regression tests + re-run quality gates.

---

*Audit date: 2026-02-18 | Method: raw code extraction + ripgrep*
