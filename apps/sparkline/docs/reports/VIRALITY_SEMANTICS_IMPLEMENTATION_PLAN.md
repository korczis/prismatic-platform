# Virality Semantics Fix Implementation Plan

**Date**: 2025-01-17
**Status**: REVIEW REQUIRED - NO IMPLEMENTATION YET
**Scope**: Evidence-based fixes for confirmed virality semantic inconsistencies

## 1. Executive Summary

This plan addresses four confirmed semantic issues in Sparkline's virality field handling:

1. **`viral_potential_detected` uses wrong metric**: Checks simulation `viral_probability` instead of trait `viral_potential`, causing `viral_potential=0.48` but `viral_potential_detected=false`
2. **Incorrect explanation wording**: Always says "viral probability" even when displaying trait-based `viral_potential` scores
3. **Hardcoded deterministic flag**: Always `true` even when LLM interpretation runs, violating semantic accuracy
4. **Missing field fallback confusion**: When `distribution_simulation` missing, system uses trait scores but mislabels them as "probability"

Each fix preserves existing JSON contract structure and addresses only assembly/labeling logic.

## 2. Evidence Map

| Field | Current Source | Correct Meaning | Code Location | Issue |
|-------|----------------|-----------------|---------------|--------|
| `viral_potential_detected` | `viral_probability` (simulation) | Should use `viral_potential` (trait) | `platform_gates.ex:267` | Wrong variable comparison |
| `explanations.why` | Mixed sources, fixed label | Should adapt label to source | `response_formatter.ex:622` | Hardcoded "viral probability" |
| `meta.deterministic` | Always `true` | Should be `false` when LLM runs | `response_formatter.ex:377` | No conditional logic |
| Gates input | Missing `viral_potential` | Needs trait score for comparison | `core_engine.ex:135-144` | Incomplete input data |

## 3. Root Causes (Evidence-Backed)

### Issue 1: Wrong Variable in viral_potential_detected

**Location**: `lib/sparkline/core/platform_gates.ex:267`

**Current Code**:
```elixir
viral_potential_detected: viral_probability > 0.1,
```

**Why it happens**:
- `viral_probability` comes from distribution simulation (often missing/failed)
- Users see `viral_potential` (trait-based, always present) in response
- Gate logic checks different metric than what users see
- When simulation missing, defaults to 0, so `0 > 0.1 = false`

### Issue 2: Hardcoded "viral probability" in Explanations

**Location**: `lib/sparkline/analysis/response_formatter.ex:622`

**Current Code**:
```elixir
# Line 616-618: Tries trait first, falls back to simulation
viral_prob =
  get_in(result, [:trait_analysis, :virality_scores, :viral_potential]) ||
    get_in(result, [:distribution_simulation, :viral_probability]) || 0

# Line 622: Always says "probability" regardless of source
reasons ++ ["Content has #{Float.round(viral_prob * 100, 0)}% viral probability"]
```

**Why it happens**:
- Code correctly prioritizes trait source over simulation
- But output label doesn't adapt to actual source used
- When trait source used, should say "viral potential", not "probability"

### Issue 3: Hardcoded Deterministic Flag

**Location**: `lib/sparkline/analysis/response_formatter.ex:377`

**Current Code**:
```elixir
deterministic: true,
```

**Why it happens**:
- No conditional logic checks if LLM interpretation ran
- Lines 248-277 show LLM can run when `interpret == true`
- When LLM succeeds (line 263), response not deterministic
- Should be `false` when LLM interpretation succeeds

### Issue 4: Missing viral_potential in Gates Input

**Location**: `lib/sparkline/analysis/core_engine.ex:135-144`

**Current Code**:
```elixir
gates_input = %{
  viral_probability: distribution.viral_probability,
  estimated_engagement: get_in(distribution, [:engagement_distribution, :p50]) || 0,
  confidence_score: get_in(distribution, [:confidence_factors, :base_confidence]) || 0.5,
  # ... viral_potential NOT PROVIDED
}
```

**Why it happens**:
- Platform gates need `viral_potential` for correct comparison
- Only `viral_probability` passed from distribution simulation
- Trait analysis `viral_potential` available but not included

## 4. Proposed Fix Plan (NO IMPLEMENTATION)

### Fix 1: Correct viral_potential_detected Variable

**File**: `lib/sparkline/core/platform_gates.ex`
**Function**: `evaluate_gates/2` around line 267
**Change**: Use `viral_potential` instead of `viral_probability`

**Why this doesn't change JSON contract**: Field name and type remain identical, only internal comparison logic changes

**Fallback behavior**: When `viral_potential` missing, default to 0 (same as current fallback)

### Fix 2: Add viral_potential to Gates Input

**File**: `lib/sparkline/analysis/core_engine.ex`
**Function**: Around line 135-144 where `gates_input` built
**Change**: Extract `viral_potential` from trait analysis and include in gates input

**Why this doesn't change JSON contract**: Internal data passing only, no response structure changes

**Fallback behavior**: Default to 0 when trait analysis missing or incomplete

### Fix 3: Adaptive Terminology in Explanations

**File**: `lib/sparkline/analysis/response_formatter.ex`
**Function**: `generate_why_explanations/1` around line 616-622
**Change**: Match label to actual data source used

**Why this doesn't change JSON contract**: Field name and structure identical, only text content adapts

**Fallback behavior**: Default to "viral potential" when both sources missing

### Fix 4: Dynamic Deterministic Flag

**File**: `lib/sparkline/analysis/response_formatter.ex`
**Function**: `build_meta/2` around line 377
**Change**: Set based on whether LLM interpretation succeeded

**Why this doesn't change JSON contract**: Field name and type remain boolean, only value reflects semantic accuracy

**Fallback behavior**: Default to `true` when interpretation status unclear

## 5. Proposed Diffs (Before/After)

### Fix 1: platform_gates.ex

```diff
# lib/sparkline/core/platform_gates.ex around line 267
 summary: %{
   average_gate_probability: Float.round(avg_gate_probability, 3),
   best_platform: best_platform.platform,
   best_platform_probability: best_platform.probability,
-  viral_potential_detected: viral_probability > 0.1,
+  viral_potential_detected: viral_potential > 0.1,
   recommended_platforms:
```

**Dependencies**: Requires Fix 2 to provide `viral_potential` in input

### Fix 2: core_engine.ex

```diff
# lib/sparkline/analysis/core_engine.ex around line 135-144
 gates_input = %{
   viral_probability: distribution.viral_probability,
+  viral_potential: get_in(trait_analysis, [:virality_scores, :viral_potential]) || 0,
   estimated_engagement: get_in(distribution, [:engagement_distribution, :p50]) || 0,
   confidence_score: get_in(distribution, [:confidence_factors, :base_confidence]) || 0.5,
```

**Note**: `trait_analysis` variable available in scope from earlier computation

### Fix 3: response_formatter.ex explanations

```diff
# lib/sparkline/analysis/response_formatter.ex around line 616-625
 defp generate_why_explanations(result) do
   reasons = []

-  # Use viral potential from trait_analysis (same source as analysis_traits.virality_scores)
-  viral_prob =
-    get_in(result, [:trait_analysis, :virality_scores, :viral_potential]) ||
-      get_in(result, [:distribution_simulation, :viral_probability]) || 0
+  # Check data source to use appropriate terminology
+  trait_viral_potential = get_in(result, [:trait_analysis, :virality_scores, :viral_potential])
+  sim_viral_probability = get_in(result, [:distribution_simulation, :viral_probability])
+
+  {viral_value, viral_label} = cond do
+    trait_viral_potential -> {trait_viral_potential, "viral potential"}
+    sim_viral_probability -> {sim_viral_probability, "viral probability"}
+    true -> {0, "viral potential"}  # Default fallback
+  end

   reasons =
-    if viral_prob > 0.3 do
-      reasons ++ ["Content has #{Float.round(viral_prob * 100, 0)}% viral probability"]
+    if viral_value > 0.3 do
+      reasons ++ ["Content has #{Float.round(viral_value * 100, 0)}% #{viral_label}"]
     else
-      reasons ++ ["Limited viral potential (#{Float.round(viral_prob * 100, 0)}%)"]
+      reasons ++ ["Limited #{viral_label} (#{Float.round(viral_value * 100, 0)}%)"]
     end
```

### Fix 4: response_formatter.ex deterministic flag

**REQUIRES INVESTIGATION**: Function signature for `build_meta/2` and how to detect LLM success

```diff
# lib/sparkline/analysis/response_formatter.ex around line 25
-def format_response(analysis_result, input, interpret \\ false) do
+def format_response(analysis_result, input, interpret \\ false) do
   # ... existing code until interpretation generation ...

+  # Track if LLM interpretation succeeded
+  llm_interpretation_succeeded = case interpretation result do
+    %{} = interp when interpret == true ->
+      # Check if interpretation came from LLM vs template
+      # NOT VERIFIED: Need to identify LLM vs template source
+      Map.has_key?(interp, :llm_generated) # PLACEHOLDER LOGIC
+    _ -> false
+  end

   # ... later in build_meta call ...
-  meta = build_meta(analysis_result, input, warnings)
+  meta = build_meta(analysis_result, input, warnings, llm_interpretation_succeeded)
```

**CRITICAL**: Fix 4 diff marked as NOT VERIFIED - needs investigation of how to detect LLM vs template interpretation

### Updated build_meta function

```diff
# lib/sparkline/analysis/response_formatter.ex around line 377
-defp build_meta(result, input, warnings) do
+defp build_meta(result, input, warnings, llm_used \\ false) do
   # ... existing code ...
   %{
     engine_version: "1.3.0",
     request_id: input.request_id,
-    deterministic: true,
+    deterministic: !llm_used,
     timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
```

## 6. Test Plan (Minimal, Targeted)

### New Tests Required

**File**: `test/sparkline/core/platform_gates_test.exs`
**Test**: "viral_potential_detected uses trait metric not simulation metric"
```elixir
test "viral_potential_detected uses trait viral_potential" do
  input = %{
    viral_potential: 0.48,    # Trait-based score
    viral_probability: 0.07   # Simulation-based (should be ignored for detection)
  }

  result = PlatformGates.evaluate_gates(input, %{})

  # Should be true because viral_potential (0.48) > 0.1
  assert result.summary.viral_potential_detected == true
end
```

**File**: `test/sparkline/analysis/response_formatter_test.exs`
**Test**: "explanations adapt terminology to data source"
```elixir
test "explanations say 'viral potential' when using trait source" do
  result = %{
    trait_analysis: %{virality_scores: %{viral_potential: 0.6}}
    # No distribution_simulation
  }

  response = ResponseFormatter.format_response(result, %Input{}, false)

  # Should say "viral potential" not "viral probability"
  assert Enum.any?(response.explanations.why, &String.contains?(&1, "viral potential"))
  refute Enum.any?(response.explanations.why, &String.contains?(&1, "viral probability"))
end

test "explanations say 'viral probability' when using simulation source" do
  result = %{
    # No trait_analysis
    distribution_simulation: %{viral_probability: 0.6}
  }

  response = ResponseFormatter.format_response(result, %Input{}, false)

  # Should say "viral probability" when using simulation
  assert Enum.any?(response.explanations.why, &String.contains?(&1, "viral probability"))
end
```

**File**: `test/sparkline/analysis/response_formatter_test.exs`
**Test**: "meta.deterministic reflects LLM usage"
```elixir
test "meta.deterministic is false when LLM interpretation runs" do
  # This test requires investigation of LLM detection mechanism
  # PLACEHOLDER until Fix 4 implementation details confirmed
end
```

### Modified Tests

**File**: `test/sparkline_web/controllers/api/v1/golden_contract_regression_test.exs`
**Modification**: Verify viral_potential_detected logic
```elixir
# Add assertion to existing virality test
test "virality_scores contains full Golden structure" do
  # ... existing test ...

  # NEW: Verify viral_potential_detected uses trait metric
  traits = response["analysis_traits"]
  viral_potential = traits["virality_scores"]["viral_potential"]
  gates_summary = response["platform_intelligence"]["decision_gates_summary"]
  detected = gates_summary["viral_potential_detected"]

  # Detection should match trait score vs threshold
  expected_detected = viral_potential > 0.1
  assert detected == expected_detected,
    "viral_potential_detected should match trait viral_potential (#{viral_potential}) > 0.1"
end
```

## 7. Validation Checklist (for Humans)

Post-implementation validation by inspecting single JSON response:

### Scenario 1: Trait Score Present, Simulation Missing
**Given**: `viral_potential = 0.48`, `distribution_simulation` missing
**Expected**:
- [ ] `viral_potential_detected = true` (0.48 > 0.1)
- [ ] `explanations.why` contains "viral potential" (not "probability")
- [ ] `meta.deterministic = true` (no LLM, assuming template interpretation)

### Scenario 2: Both Trait and Simulation Present
**Given**: `viral_potential = 0.48`, `viral_probability = 0.07`
**Expected**:
- [ ] `viral_potential_detected = true` (uses trait score 0.48 > 0.1, ignores simulation 0.07)
- [ ] `explanations.why` contains "viral potential" (trait source prioritized)
- [ ] Values consistent with trait prioritization

### Scenario 3: LLM Interpretation Runs
**Given**: `interpret = true` and LLM succeeds
**Expected**:
- [ ] `meta.deterministic = false` (LLM introduces non-determinism)
- [ ] `interpretation` contains LLM-generated content
- [ ] No "interpretation_fallback" warning in meta.warnings

### Scenario 4: Only Simulation Present
**Given**: No trait analysis, `viral_probability = 0.3`
**Expected**:
- [ ] `viral_potential_detected = false` (no trait data, defaults to 0 < 0.1)
- [ ] `explanations.why` contains "viral probability" (simulation source used)
- [ ] Fallback behavior handles missing trait gracefully

### Cross-Check Requirements
- [ ] All existing API response structure preserved
- [ ] No new top-level keys added
- [ ] No renamed fields
- [ ] Explanation text grammatically correct in all scenarios
- [ ] No regression in other virality-related fields

## 8. Risk / Rollback Plan

### Why These Changes Are Low Risk

1. **JSON Contract Preservation**: Zero changes to field names, types, or structure
2. **Assembly Logic Only**: No engine computation changes, only response formatting
3. **Graceful Fallbacks**: All fixes include default behaviors when data missing
4. **Backwards Compatibility**: Existing API consumers see same field structure
5. **Minimal Code Surface**: 4 specific locations, well-isolated changes

### Rollback Procedures

**Individual Fix Rollback**:
```bash
# Fix 1: Revert platform_gates.ex
git checkout HEAD~1 -- lib/sparkline/core/platform_gates.ex

# Fix 2: Revert core_engine.ex
git checkout HEAD~1 -- lib/sparkline/analysis/core_engine.ex

# Fix 3: Revert response_formatter.ex explanations
git checkout HEAD~1 -- lib/sparkline/analysis/response_formatter.ex

# Run tests to verify rollback
mix test test/sparkline/core/platform_gates_test.exs
```

**Complete Rollback**:
```bash
# Revert entire commit
git revert <commit-hash>

# Verify API responses unchanged
curl -X POST staging-api/analyze_jwt | jq '.platform_intelligence.decision_gates_summary.viral_potential_detected'
```

### Monitoring Post-Deployment

**Key Metrics to Watch**:
- [ ] `viral_potential_detected` true/false distribution matches expectations
- [ ] No increase in API 500 errors
- [ ] Explanation text quality maintained
- [ ] No missing fields in responses

**Immediate Rollback Triggers**:
- 500 error rate increases >1%
- Missing required fields in responses
- Explanation text malformed/nonsensical
- viral_potential_detected accuracy drops below baseline

---

**Implementation Status**: PLAN COMPLETE - AWAITING REVIEW APPROVAL
**Next Step**: Review and approve this plan before any code changes
**Risk Level**: LOW (assembly logic only, full rollback capability)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
