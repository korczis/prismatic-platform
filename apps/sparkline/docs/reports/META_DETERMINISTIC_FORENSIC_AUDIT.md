# META_DETERMINISTIC_FORENSIC_AUDIT

## Executive Summary

**Problem**: `meta.deterministic` is currently hardcoded to `true` (line 377 in response_formatter.ex) regardless of whether LLM interpretation was actually used, creating semantic incorrectness.

**Finding**: The existing code provides clear detection signals via the warnings array. When LLM interpretation fails and falls back to template, a specific warning is added with code `"interpretation_fallback"`.

**Recommendation**: Use the presence of `"interpretation_fallback"` warning as the detection mechanism. Set `meta.deterministic = false` when LLM interpretation succeeds (no fallback warning), and `true` when using deterministic template interpretation.

## Evidence Map

### 1. Interpretation Paths

#### LLM Interpretation Module
- **File**: `lib/sparkline/analysis/interpretation_llm.ex`
- **Function**: `interpret/1` (line 47)
- **Return Types**:
  - Success: `{:ok, interpretation_result}` where `interpretation_result` is a map with headline, what_is_happening, why_this_limits, summary
  - Failure: `{:error, reason}` where reason can be `:api_key_missing`, `:timeout`, `{:api_error, status}`, or other atoms
- **Evidence**: Lines 46-68 show the function signature and error handling

#### Template Interpretation Module
- **File**: `lib/sparkline/analysis/interpretation_layer.ex`
- **Function**: `interpret/1` (line 137)
- **Return Type**: Always returns a map (no error tuple) with headline, what_is_happening, why_this_limits, summary
- **Evidence**: Lines 137-148 show pure function that always succeeds

#### Orchestrator
- **File**: `lib/sparkline/analysis/response_formatter.ex`
- **Function**: `generate_interpretation_with_warnings/5` (line 244)
- **Evidence**: Lines 244-284 show the complete orchestration logic:
  - Line 248: `if interpret do` - checks if LLM interpretation is requested
  - Line 262: Calls `InterpretationLLM.interpret(core_analysis)`
  - Lines 263-264: On success, returns LLM interpretation with initial warnings only
  - Lines 266-276: On error, adds `"interpretation_fallback"` warning and uses template
  - Lines 279-281: When `interpret` is false, uses template directly with no fallback warning

### 2. Meta.deterministic Building

- **File**: `lib/sparkline/analysis/response_formatter.ex`
- **Function**: `build_meta/3` (line 367)
- **Current Logic**: Line 377 - `deterministic: true,` (hardcoded)
- **Evidence**: No computation, always returns true regardless of interpretation method

### 3. Contract Enforcement

- **File**: `lib/sparkline/analysis/contract_enforcer.ex`
- **Invariant**: `:meta_deterministic` (line 36)
- **Rule**: `"meta.deterministic must be true"` (HARD violation)
- **Validation**: Lines 145-148 check that `meta["deterministic"] === true`

**CRITICAL FINDING**: The contract currently REQUIRES `deterministic` to be `true`. Setting it to `false` would violate a HARD contract invariant and fail validation.

## Candidate Detection Mechanisms

### Mechanism 1: Warning-Based Detection (RECOMMENDED)

**Evidence**:
- Lines 269-273 in response_formatter.ex create a specific warning when LLM fails:
```elixir
warning = %{
  code: "interpretation_fallback",
  message: "LLM interpretation unavailable, using template-based fallback",
  details: %{reason: format_llm_error_reason(reason)}
}
```

**Pros**:
- Already exists in code, no new plumbing needed
- Warning is only added when LLM fails, not when template is used directly
- Warnings array is passed to `build_meta/3` function (line 367, parameter 3)
- Clear semantic signal of what happened

**Cons**:
- Indirect signal (inferring from absence of warning)
- If warnings implementation changes, detection could break

### Mechanism 2: Return Tuple Inspection

**Evidence**:
- LLM returns `{:ok, interpretation}` or `{:error, reason}` (lines 263, 266)
- Template returns bare map (line 280)

**Pros**:
- Direct signal from actual function returns
- Clear success/failure semantics

**Cons**:
- Information is lost after orchestration function returns
- Would require passing additional state through to build_meta

### Mechanism 3: Internal Flag Plumbing (NOT RECOMMENDED)

Would require modifying `generate_interpretation_with_warnings` to return a third element indicating LLM usage, then passing this through to `build_meta`.

**Cons**:
- Requires code changes to function signatures
- More invasive than using existing signals

## Recommended Mechanism & Rationale

**Use Warning-Based Detection** in `build_meta/3`:

1. Check if warnings array contains an entry with `code: "interpretation_fallback"`
2. If found: LLM was attempted but failed, template was used → `deterministic: true`
3. If not found AND interpretation was requested: LLM succeeded → `deterministic: false`
4. If interpretation was not requested: template used directly → `deterministic: true`

**However, there's a CRITICAL BLOCKER**: The contract enforcer REQUIRES `deterministic` to be `true`. We need to first understand if this is intentional or if the contract needs updating.

## Proposed Minimal Diff(s)

### Option A: Fix Contract First (IF ALLOWED)

**File**: `lib/sparkline/analysis/contract_enforcer.ex`
**Change**: Update line 36 from HARD to SOFT violation or remove the requirement

```diff
- {:meta_deterministic, :hard, "meta.deterministic must be true"},
+ {:meta_deterministic, :soft, "meta.deterministic should reflect interpretation method"},
```

Then update response_formatter.ex:

**File**: `lib/sparkline/analysis/response_formatter.ex`
**Function**: `build_meta/3` (starting line 367)

```diff
  defp build_meta(input, result, warnings) do
    vision_meta = build_vision_metadata(input, result)

    # TRUTH ENFORCEMENT: Report EXACT count - no fabrication
    scenarios = get_in(result, [:counterfactuals, :scenarios]) || []
    counterfactuals_total = length(scenarios)

+   # Determine if response is deterministic based on interpretation method
+   has_interpretation_fallback = Enum.any?(warnings, fn w ->
+     Map.get(w, :code) == "interpretation_fallback"
+   end)
+
+   # If no fallback warning and interpretation was requested, LLM was used successfully
+   # Note: We need to know if interpret flag was true, but it's not passed to build_meta
+   # This is a limitation - we can only detect fallback, not direct template use
+   deterministic = has_interpretation_fallback

    %{
      engine_version: "1.3.0",
      request_id: input.request_id,
-     deterministic: true,
+     deterministic: deterministic,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
```

### Option B: Keep Contract, Add Internal Documentation (SAFEST)

If the contract cannot be changed, document the semantic mismatch:

**File**: `lib/sparkline/analysis/response_formatter.ex`
**Line**: 377

```diff
-     deterministic: true,
+     # CONTRACT REQUIREMENT: Must always be true per JWT Golden Contract invariant
+     # NOTE: This is semantically incorrect when LLM interpretation is used
+     # TODO: Update contract to allow false when non-deterministic interpretation used
+     deterministic: true,
```

## Test Plan

### Test 1: Template Interpretation (Direct)
- **File**: `test/sparkline/analysis/response_formatter_test.exs`
- **Test Name**: `"sets deterministic true when template interpretation used"`
- **Setup**: Call `format_response(result, input, false)` (interpret = false)
- **Assertion**: `assert response.meta.deterministic == true`
- **Expected**: PASS (no warnings, template used)

### Test 2: LLM Interpretation Success
- **File**: `test/sparkline/analysis/response_formatter_test.exs`
- **Test Name**: `"sets deterministic false when LLM interpretation succeeds"`
- **Setup**: Mock `InterpretationLLM.interpret/1` to return `{:ok, interpretation}`
- **Call**: `format_response(result, input, true)`
- **Assertion**: `assert response.meta.deterministic == false`
- **Expected**: CURRENTLY WOULD FAIL due to contract violation

### Test 3: LLM Interpretation Fallback
- **File**: `test/sparkline/analysis/response_formatter_test.exs`
- **Test Name**: `"sets deterministic true when LLM fails and template fallback used"`
- **Setup**: Mock `InterpretationLLM.interpret/1` to return `{:error, :timeout}`
- **Call**: `format_response(result, input, true)`
- **Assertion**: `assert response.meta.deterministic == true`
- **Assertion**: `assert "interpretation_fallback" in warning_codes`
- **Expected**: PASS

## Validation Checklist

To manually verify in a JSON response:

1. **Check warnings array**: Look for `code: "interpretation_fallback"`
2. **Check interpretation content**: LLM interpretations are more dynamic/contextual vs template's fixed phrases
3. **Check meta.deterministic**: Currently always `true` (hardcoded)
4. **Check logs**: Look for "LLM interpretation failed" debug messages

## Critical Finding

**The contract enforcer currently REQUIRES `meta.deterministic` to be `true` as a HARD invariant**. This means:

1. We cannot set it to `false` without violating the contract
2. The contract would need to be updated first
3. This might be intentional - the field might represent "engine determinism" not "response determinism"

**Recommendation**: Before implementing any change, clarify with stakeholders whether:
- The contract requirement is correct and field should always be `true`
- The contract needs updating to allow `false` when LLM interpretation is used
- The field semantics need clarification (engine vs full response determinism)

## Detection Without Contract Changes

If contract cannot be changed, we can still detect LLM usage internally:

```elixir
# In any code that needs to know:
llm_was_used = not Enum.any?(response.meta.warnings, fn w ->
  Map.get(w, :code) == "interpretation_fallback"
end) and response.meta.warnings != []
```

This detection works but doesn't fix the semantic incorrectness of `meta.deterministic`.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
