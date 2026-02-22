# VIRALITY SEMANTICS FORENSIC AUDIT

**Date**: 2025-01-17
**Scope**: Forensic investigation of virality field semantics, computation, and labeling contradictions
**Status**: CRITICAL - Multiple semantic inconsistencies found

## EXECUTIVE SUMMARY

This audit reveals significant semantic inconsistencies in Sparkline's virality field handling:

1. **TWO DIFFERENT METRICS** exist: `viral_potential` (trait-based, 0-1 score) and `viral_probability` (simulation-based, 0-1 probability)
2. **THRESHOLD LOGIC BUG**: `viral_potential_detected` uses `viral_probability` (not `viral_potential`) for comparison
3. **TERMINOLOGY CONFUSION**: "viral probability" referenced in explanations when displaying "viral potential"
4. **DETERMINISTIC FLAG ERROR**: Always `true` even when LLM interpretation runs
5. **MISSING FIELD**: `distribution_simulation` often absent, causing fallback to trait scores

## 1. FIELD TRACING WITH FILE:LINE EVIDENCE

### 1.1 `analysis_traits.virality_scores.viral_potential`

**Computation Source**:
- `lib/sparkline/analysis/core_engine.ex:596-625` - `run_trait_analysis()`
- `lib/sparkline/core/virality_scorer.ex` - Computes from trait profile
- **Data Type**: Float 0.0-1.0 representing trait-based viral potential score

**Assembly in Response**:
- `lib/sparkline/analysis/response_formatter.ex:493-518` - `extract_analysis_traits()`
- Line 499-500: Extracts `virality_scores` from `result.trait_analysis`
- Line 517: Returns full `virality_scores` map as-is

### 1.2 `distribution_simulation.viral_probability`

**Computation Source**:
- `lib/sparkline/core/distribution_simulator.ex:313-323` - `calculate_viral_probability()`
- Line 318-319: `mean * @viral_threshold_multiplier` (10x mean engagement)
- **Data Type**: Float 0.0-1.0 representing Monte Carlo simulation probability

**Assembly in Response**:
- `lib/sparkline/analysis/core_engine.ex:112` - Task runs `run_distribution_simulation()`
- `lib/sparkline/analysis/core_engine.ex:221` - Assigned to `distribution_simulation:`
- **NOTE**: Field often missing when simulation fails or times out

### 1.3 `platform_intelligence.decision_gates_summary.viral_potential_detected`

**Computation Source**:
- `lib/sparkline/core/platform_gates.ex:267` - **CRITICAL BUG LOCATION**
  ```elixir
  viral_potential_detected: viral_probability > 0.1,
  ```
- Uses `viral_probability` from distribution simulation input (NOT `viral_potential`)

**Assembly in Response**:
- `lib/sparkline/platform_intelligence/builder.ex:164` - Passes through from gate_summary
- Line 166: Hardcoded threshold exposed: `"viral_detection_threshold" => 0.1`

### 1.4 `explanations.why` Wording

**Source**:
- `lib/sparkline/analysis/response_formatter.ex:612-625` - `generate_why_explanations()`
- Line 616-618: Tries trait viral_potential FIRST, falls back to distribution viral_probability
- Line 622: **BUG**: Says "viral probability" regardless of source:
  ```elixir
  reasons ++ ["Content has #{Float.round(viral_prob * 100, 0)}% viral probability"]
  ```

### 1.5 `meta.deterministic`

**Source**:
- `lib/sparkline/analysis/response_formatter.ex:377` - `build_meta()`
- Line 377: **HARDCODED**: `deterministic: true,`
- No conditional logic based on LLM usage

## 2. SEMANTIC CONTRADICTIONS

### 2.1 Viral Potential vs Viral Probability Confusion

**Evidence**:
```elixir
# platform_gates.ex:267 - WRONG VARIABLE
viral_potential_detected: viral_probability > 0.1,  # Uses simulation probability

# response_formatter.ex:616-618 - MIXED SOURCES
viral_prob =
  get_in(result, [:trait_analysis, :virality_scores, :viral_potential]) ||  # Trait score
  get_in(result, [:distribution_simulation, :viral_probability]) || 0       # Simulation

# response_formatter.ex:622 - WRONG LABEL
["Content has #{Float.round(viral_prob * 100, 0)}% viral probability"]  # Always says "probability"
```

### 2.2 Threshold Logic Error

**Evidence from platform_gates.ex:267**:
- `viral_potential_detected` checks `viral_probability > 0.1`
- But `viral_probability` comes from distribution simulation (often missing)
- Should check trait-based `viral_potential` which is always present
- User sees `viral_potential = 0.48` but `viral_potential_detected = false`

### 2.3 Missing Field Dependencies

**Evidence**:
- `distribution_simulation` often missing (timeout/error in core_engine.ex:112)
- Fallback chain uses trait scores but labels them as "probability"
- No error indication when simulation fails

### 2.4 Deterministic Flag Contradiction

**Evidence from response_formatter.ex:377**:
```elixir
deterministic: true,  # ALWAYS true
```
But line 249-276 shows LLM interpretation CAN run when `interpret == true`

## 3. ROOT CAUSE ANALYSIS

### Why `viral_potential_detected = false` when `viral_potential = 0.48`?

**Root Cause**: Wrong variable checked
1. User sees `analysis_traits.virality_scores.viral_potential = 0.48` (trait-based)
2. Gate checks `viral_probability` from distribution_simulation (different field)
3. Distribution simulation often missing/failed, defaults to 0
4. `0 > 0.1` = false, so `viral_potential_detected = false`

### Why explanations reference "viral probability"?

**Root Cause**: Hardcoded string doesn't adapt to source
1. Code tries trait `viral_potential` first (line 617)
2. Falls back to simulation `viral_probability` (line 618)
3. But output always says "viral probability" (line 622)
4. Should say "viral potential" when using trait source

### Why `meta.deterministic = true` with LLM?

**Root Cause**: No conditional logic
1. Line 377 hardcodes `deterministic: true`
2. No check for whether LLM interpretation ran
3. Should be `false` when `interpret == true` and LLM succeeds

## 4. MINIMAL FIX PROPOSALS

### Fix 1: Correct viral_potential_detected Logic
```elixir
# platform_gates.ex:267 - Use correct variable
# OLD:
viral_potential_detected: viral_probability > 0.1,

# NEW:
viral_potential_detected: viral_potential > 0.1,
```
**Note**: Requires passing `viral_potential` into evaluate_gates()

### Fix 2: Adaptive Terminology in Explanations
```elixir
# response_formatter.ex:615-625
defp generate_why_explanations(result) do
  reasons = []

  # Check trait source first
  trait_viral_potential = get_in(result, [:trait_analysis, :virality_scores, :viral_potential])
  sim_viral_probability = get_in(result, [:distribution_simulation, :viral_probability])

  {viral_value, viral_label} = if trait_viral_potential do
    {trait_viral_potential, "viral potential"}  # Trait-based
  else
    {sim_viral_probability || 0, "viral probability"}  # Simulation-based
  end

  reasons = if viral_value > 0.3 do
    reasons ++ ["Content has #{Float.round(viral_value * 100, 0)}% #{viral_label}"]
  else
    reasons ++ ["Limited #{viral_label} (#{Float.round(viral_value * 100, 0)}%)"]
  end
  # ...
end
```

### Fix 3: Dynamic Deterministic Flag
```elixir
# response_formatter.ex:25 - Track LLM usage
def format_response(analysis_result, input, interpret \\ false) do
  # ... existing code ...

  # Track if LLM was actually used
  llm_used = interpret && interpretation_succeeded?(interpretation)

  # In build_meta:
  deterministic: !llm_used,
```

### Fix 4: Pass viral_potential to PlatformGates
```elixir
# core_engine.ex:135-145 - Include viral_potential
gates_input = %{
  viral_probability: distribution.viral_probability,
  viral_potential: trait_analysis[:virality_scores][:viral_potential] || 0,  # ADD THIS
  # ... rest of fields
}

# platform_gates.ex - Use viral_potential for detection
viral_potential_detected: viral_potential > 0.1,  # Or keep both with OR logic
```

## 5. VALIDATION CHECKLIST

### Pre-Deployment Tests

- [ ] Verify `viral_potential_detected = true` when `viral_potential >= 0.1`
- [ ] Confirm explanations say "viral potential" when using trait scores
- [ ] Confirm explanations say "viral probability" when using simulation
- [ ] Verify `meta.deterministic = false` when LLM interpretation succeeds
- [ ] Check all virality fields present in golden contract test
- [ ] Regression test: existing API responses maintain structure

### Post-Deployment Validation

- [ ] Monitor for `viral_potential_detected` accuracy
- [ ] Check explanation terminology matches displayed metrics
- [ ] Verify deterministic flag correlates with LLM usage
- [ ] Confirm no new 500 errors or missing fields

## RECOMMENDATIONS

### Immediate (P0)
1. Fix `viral_potential_detected` logic to use correct variable
2. Update explanation wording to match data source

### Short-term (P1)
1. Add `distribution_simulation` fallback handling
2. Fix deterministic flag logic
3. Add debug info about which viral metric is displayed

### Long-term (P2)
1. Unify viral metrics into single consistent model
2. Add explicit "data_source" field to indicate trait vs simulation
3. Improve error handling for missing simulation data

## APPENDIX: Affected Files

1. `lib/sparkline/core/platform_gates.ex:267` - Wrong variable in viral_potential_detected
2. `lib/sparkline/analysis/response_formatter.ex:622` - Hardcoded "viral probability" text
3. `lib/sparkline/analysis/response_formatter.ex:377` - Hardcoded deterministic: true
4. `lib/sparkline/analysis/core_engine.ex:135-145` - Missing viral_potential in gates_input
5. `lib/sparkline/platform_intelligence/builder.ex:164` - Passes through incorrect detection

---

**Audit Complete**: 5 critical semantic issues identified with surgical fix proposals.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
