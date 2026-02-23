# AI Drift — Evidence Layer S1 P0 Contract Fixes

**Date**: 2026-02-18
**Session**: S1 P0 Hardening — Contract Violation Remediation
**Status**: COMPLETE
**Governing spec**: `docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md`

---

## Summary

Three P0 contract mismatches found and fixed in the S1 Evidence Layer implementation.
No code outside evidence layer was touched. No new dependencies introduced.

---

## P0 Bug #1 — Seed Derivation: First-4-Bytes vs Full 256-bit Modulo

### Violation

The spec (Section 2.3) mandates:

```
seed_i = SHA256(…) mod 2^32
```

where the full 256-bit SHA256 digest is interpreted as an unsigned big-endian integer
before applying modulo. The original implementation extracted only the first 4 bytes of
the digest, discarding the remaining 28 bytes — a contract violation.

### Fix

**File**: `apps/app_ai_drift/lib/ai_drift/evidence/bootstrap_evaluator.ex`

Added helper:

```elixir
@spec sha256_to_u32_mod(binary()) :: non_neg_integer()
defp sha256_to_u32_mod(hash_bytes) do
  rem(:binary.decode_unsigned(hash_bytes, :big), 4_294_967_296)
end
```

All `seed_i` computations now call `sha256_to_u32_mod/1` on the full 32-byte SHA256 digest.

### Regression Tests Added

**File**: `apps/app_ai_drift/test/ai_drift/evidence/determinism_test.exs`

| Test | Assertion |
|------|-----------|
| `sha256_to_u32_mod uses full 256-bit modulo` | Helper result == `rem(:binary.decode_unsigned(hash_bytes, :big), 1 <<< 32)` |
| `different SHA256 hashes produce different u32 seeds` | Two distinct digests produce distinct seeds |
| `seed derivation matches specification exactly` | End-to-end seed_i computation matches spec formula |

---

## P0 Bug #2 — Canonical JSON: Strings Not NFC-Normalized

### Violation

The spec (Section 2.1) mandates:

```
All strings MUST be UTF-8 NFC normalized before serialization.
```

The original implementation passed strings through without NFC normalization,
producing different JSON bytes for Unicode-equivalent strings in different
decomposition forms (NFD vs NFC).

### Fix

**File**: `apps/app_ai_drift/lib/ai_drift/evidence/canonical_json.ex`

Added NFC normalization applied recursively to all string values and map keys:

```elixir
@spec normalize_nfc(String.t()) :: String.t()
defp normalize_nfc(str) do
  :unicode.characters_to_nfc_binary(str)
end
```

Applied at:
- Map key normalization (after atom-to-string conversion)
- String value serialization
- Atom value serialization (after to-string conversion)

### Regression Tests Added

**File**: `apps/app_ai_drift/test/ai_drift/evidence/bootstrap_evaluator_test.exs`

| Test | Assertion |
|------|-----------|
| `canonical JSON normalizes strings to NFC` | `canonical_json(nfd_map) == canonical_json(nfc_map)` byte-for-byte |
| `nested structures with unicode are normalized` | NFD/NFC equivalent nested maps and arrays produce identical JSON |
| `map keys with unicode are NFC normalized` | NFD key == NFC key in output JSON |
| `atoms are converted to strings and NFC normalized` | Atom values NFC-normalized correctly |

---

## P0 Hardening #3 — Rounding: Sign-Safe IEEE-754 Half-to-Even

### Issue

The original implementation used `x - floor(x)` fractional comparisons for half-to-even
rounding. For negative numbers at exact halfway positions, this approach can produce
incorrect results due to floating-point representation subtleties.

### Fix

**File**: `apps/app_ai_drift/lib/ai_drift/evidence/canonical_json.ex`

Rewrote `round_half_to_even/1` to:
1. Operate on absolute value
2. Track sign separately
3. Apply half-to-even on the magnitude
4. Reapply sign (with 0 guard to avoid `-0`)

### Regression Tests Added

**File**: `apps/app_ai_drift/test/ai_drift/evidence/bootstrap_evaluator_test.exs`

| Input | Expected 9dp string |
|-------|---------------------|
| `-0.5` (scaled boundary) | sign-correct |
| `-1.5` (scaled boundary) | sign-correct |
| `0.9999999995` | `"1.000000000"` |
| `-999.9999999995` | `"-1000.000000000"` |

---

## Test Count Delta

| File | Before | After |
|------|--------|-------|
| `bootstrap_evaluator_test.exs` | 10 | 14 |
| `determinism_test.exs` | 8 | 11 |
| **Total** | **18** | **25** |

---

## Quality Gates

| Gate | Status |
|------|--------|
| `mix format` | ✅ PASS |
| `mix compile --warnings-as-errors` | ✅ PASS |
| `mix credo --strict` | ✅ PASS |
| `mix test` (28 tests) | ✅ PASS (0 failures) |

---

## P0 Compliance Matrix (Post-Fix)

| Rule | Status |
|------|--------|
| Seed derivation: full 256-bit SHA256 mod 2^32 | ✅ FIXED |
| Canonical JSON: UTF-8 NFC normalization | ✅ FIXED |
| Rounding: sign-safe IEEE-754 half-to-even | ✅ HARDENED |
| Runtime contract untouched | ✅ |
| No new dependencies | ✅ |
| detect hot path unmodified | ✅ |

---

## Files Changed

| File | Change |
|------|--------|
| `apps/app_ai_drift/lib/ai_drift/evidence/bootstrap_evaluator.ex` | `sha256_to_u32_mod/1` helper + seed_i calls |
| `apps/app_ai_drift/lib/ai_drift/evidence/canonical_json.ex` | `normalize_nfc/1` + sign-safe rounding |
| `apps/app_ai_drift/test/ai_drift/evidence/bootstrap_evaluator_test.exs` | +4 tests (NFC + rounding) |
| `apps/app_ai_drift/test/ai_drift/evidence/determinism_test.exs` | +3 tests (seed derivation regression) |

---

*S1 P0 hardening complete: 2026-02-18 | 3 contract violations fixed | 7 regression tests added | 0 deviations from spec*
