# Stratified Counterfactuals P0/P1 Fix Plan - Engine v1.5.1 REVISED

**Date**: 2026-01-20
**Current Version**: v1.5.0
**Target Version**: v1.5.1
**Classification**: Behavioral Fix (Zero Contract Changes)
**Revision**: Minimal Blast Radius Guardrails Only

## A) Executive Summary

### What Will Change (Guardrails Only)
- **P0.1**: Replace generic "Apply specific content optimization techniques" fallback with concrete alternative
- **P0.2**: Block psychometric trait words from appearing in counterfactual content strings
- **P0.3**: Remove hardcoded "Parents:" persona template from Facebook platform advice
- **P1.1**: Convert abstract Tier 3 experiments to procedural steps (AFTER P0 validation)
- **P1.2**: Gate statistics suggestions based on content type (AFTER P0 validation)

### What Will NOT Change
- **Contract Structure**: `extensions.counterfactuals.stratified.{all, tier_1, tier_2, tier_3}` unchanged
- **Signal Processing**: All trait analysis, gate calculations, and scoring logic preserved
- **Deterministic Ordering**: 5-level sort algorithm maintained
- **JSON Schema**: All fields, types, and metadata structures preserved
- **Function Signatures**: No changes to existing function interfaces

### Why This Is Minimal Blast Radius
- **Rendering Layer Only**: Changes confined to final content string generation
- **No New Logic**: Only string replacement and blocking mechanisms
- **Preserved Infrastructure**: Signal extraction, trait processing, and JSON assembly untouched
- **Deterministic**: Same inputs produce same structure and scoring, only content strings change

---

## B) Proven Evidence Table

### Search Commands Executed
```bash
rg -n "Apply specific content optimization techniques"
rg -n "#{trait_name}"
rg -n "Parents: What's your biggest challenge"
```

### Evidence Locations

| Issue | Priority | File Path | Function | Line | Code Evidence |
|-------|----------|-----------|----------|------|--------------|
| **P0.1: Generic Fallback** | P0 | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `generate_concrete_tier1_content/2` | 1744 | `_ -> "Apply specific content optimization techniques"` |
| **P0.2: Psychometric Leak** | P0 | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `generate_trait_advice/2` | 2045 | `_ -> "Adjust #{trait_name} by adding..."` |
| **P0.3: Template Leak** | P0 | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `generate_enhanced_gate_advice/3` | 2076 | `"facebook" -> "...Parents: What's your biggest challenge..."` |

### Key Functions in Execution Flow
1. `add_stratified_counterfactuals_extension/3` (entry point ~line 1575)
2. `select_tier_1_items/2` (line 1674) → calls `generate_concrete_tier1_content/2`
3. `select_tier_2_items/2` (line 1749) → calls `generate_trait_advice/2` and `generate_enhanced_gate_advice/3`
4. All items flow through deterministic sorting at final assembly

---

## C) P0 Fixes (Guardrails Only - Rendering Layer)

### P0.1: Tier 1 Generic Fallback Guardrail

**Intent**: Eliminate generic meta-advice from Tier 1 output

**Location**: `generate_concrete_tier1_content/2` line 1744
**Current Code**:
```elixir
_ -> "Apply specific content optimization techniques"
```

**Guardrail Rule**:
```
REPLACE generic fallback with concrete structure advice:
"Convert to scannable format with clear headings or bullet points"

REASONING:
- No new analysis logic required
- Concrete and actionable
- Platform-neutral
- Deterministic replacement
```

**Implementation**: Replace single line fallback with concrete alternative
**Determinism Guarantee**: Same unknown types always produce same replacement string
**Failure Cases**: None - simple string replacement cannot fail

### P0.2: Psychometric Language Scrubber

**Intent**: Prevent trait names from reaching user-facing content

**Location**: `generate_trait_advice/2` line 2045
**Current Code**:
```elixir
_ -> "Adjust #{trait_name} by adding specific examples and concrete details"
```

**Guardrail Rule**:
```
BLOCK interpolation of psychometric terms:
- conscientiousness, extraversion, neuroticism, agreeableness, openness

REPLACE with neutral action:
"Add specific examples and concrete details to strengthen your message"

MECHANISM:
- Remove #{trait_name} interpolation entirely
- Use static neutral replacement
- Preserves advice intent without trait language
```

**Implementation**: Remove trait name interpolation, use static string
**Determinism Guarantee**: All unknown traits produce identical neutral advice
**Failure Cases**: None - removes variable interpolation risk entirely

### P0.3: Platform Persona Template Removal

**Intent**: Remove hardcoded persona examples from platform advice

**Location**: `generate_enhanced_gate_advice/3` line 2076
**Current Code**:
```elixir
"facebook" -> "Ask discussion question + tag 2-3 relevant groups. Example: 'Parents: What's your biggest challenge with...?'"
```

**Guardrail Rule**:
```
REMOVE hardcoded persona examples:
REPLACE with generic platform advice:
"Ask discussion question and consider tagging 2-3 relevant groups for broader reach"

REASONING:
- Eliminates context-inappropriate personas
- Maintains platform-specific advice value
- No content analysis required
- Static, safe replacement
```

**Implementation**: Replace Facebook advice string with persona-free version
**Determinism Guarantee**: Facebook platform always produces same safe advice
**Failure Cases**: None - static string replacement

### Deterministic Ordering Preservation

**Guarantee**: All P0 changes affect only content strings in final rendering layer
- Tier assignment logic unchanged
- Scoring (delta, confidence, improvement_potential) unchanged
- Sort keys (ui_priority, tier, impact, confidence) unchanged
- Lexicographic tie-breaking still applies to new content strings

---

## D) P1 Fixes (Heuristics - NOT ENABLED UNTIL AFTER P0 VALIDATION)

### P1.1: Tier 3 Proceduralization

**Intent**: Convert abstract experiments to concrete procedural steps

**Target Location**: Tier 3 experiment generation (based on evidence of EXPERIMENT prefix usage)

**Rule**: Transform abstract descriptions into 2-3 step format:
```
FORMAT: "EXPERIMENT: [Goal] - Step 1: [Action]. Step 2: [Action]. Step 3: [Measure]."
```

**Requirements**:
- Low effort by default (< 15 minutes)
- Clear measurement step
- No numeric performance promises
- Reputation-safe actions only

### P1.2: Statistics Suggestion Gating

**Intent**: Apply statistics suggestions only to factual content

**Target Location**: `generate_trait_advice/2` analytical thinking branch (line 2042 area)

**Rule**: Basic content type heuristic
```
IF content contains words like: "data", "study", "research", "analysis", "report" THEN
  suggest statistics
ELSE
  suggest examples/definitions
```

**Requirements**:
- Simple keyword-based heuristic
- No complex NLP analysis
- Default to example-based advice for ambiguous content

---

## E) Test Plan

### Unit Tests (Guardrail Validation)

**File**: `test/sparkline_web/controllers/api/v1/stratified_counterfactuals_p0_guardrails_test.exs`

| Test Case | Input | Expected Behavior | Assertion |
|-----------|--------|-------------------|-----------|
| **P0.1: No Generic Fallback** | Unknown trait type in Tier 1 | No "Apply specific content optimization" | `refute String.contains?(content, "Apply specific content optimization")` |
| **P0.2: No Psychometric Terms** | Any trait processing | No trait words in content | `refute Enum.any?(["conscientiousness", "extraversion", "neuroticism"], &String.contains?(content, &1))` |
| **P0.3: No Persona Injection** | Facebook platform | No "Parents:" in advice | `refute String.contains?(content, "Parents:")` |

### Golden Snapshot Tests

**File**: `test/sparkline_web/controllers/api/v1/stratified_counterfactuals_golden_v151_test.exs`

**Scope**: Only `extensions.counterfactuals.stratified.*` fields

| Content Type | Platform | Expected P0 Compliance |
|-------------|----------|------------------------|
| Generic post | LinkedIn | No generic fallback in tier_1 |
| Trait-heavy analysis | Any | No psychometric terms in any tier content |
| Social content | Facebook | No "Parents:" examples |

### Determinism Tests

```elixir
test "identical input produces identical stratified output" do
  input = %{content: "AI will transform business", platform: "linkedin"}

  result_1 = analyze_content(input)
  result_2 = analyze_content(input)
  result_3 = analyze_content(input)

  stratified_1 = result_1.extensions.counterfactuals.stratified
  stratified_2 = result_2.extensions.counterfactuals.stratified
  stratified_3 = result_3.extensions.counterfactuals.stratified

  assert stratified_1 == stratified_2
  assert stratified_2 == stratified_3
end
```

### Sensitivity Tests

```elixir
test "micro-edit produces bounded changes" do
  original = %{content: "AI will transform business", platform: "linkedin"}
  edited = %{content: "AI will transform businesses", platform: "linkedin"}

  result_1 = analyze_content(original)
  result_2 = analyze_content(edited)

  # Content strings may change but structure/scoring should be similar
  assert same_tier_structure?(result_1.extensions.counterfactuals.stratified,
                              result_2.extensions.counterfactuals.stratified)
end
```

---

## F) Versioning & Rollback Plan

### Version Label: v1.5.1

**Version Surface**: Update `extensions.counterfactuals.version` from "v1.5.0" to "v1.5.1"
**Location**: Line 1618 in `analysis_json.ex`

### Rollback Plan

**Primary Method: Git Revert**
```bash
# Identify the P0 fix commit
git log --oneline --grep="v1.5.1"

# Revert the changes
git revert <commit-hash>

# Deploy reverted version
fly deploy --app sparkline-staging --remote-only
```

**No Feature Flags**: No existing feature flag system detected for granular toggles

### Staging Verification Checklist

**Deploy Verification**:
- [ ] Version field shows "v1.5.1"
- [ ] No compilation errors or warnings
- [ ] Existing test suite passes
- [ ] Sample API calls return expected JSON structure

**P0 Compliance Verification**:
- [ ] No "Apply specific content optimization techniques" in any response
- [ ] No psychometric terms (conscientiousness, etc.) in content strings
- [ ] No "Parents:" examples in Facebook platform advice
- [ ] Deterministic ordering preserved across multiple calls

**Rollback Verification**:
- [ ] Version field reverts to "v1.5.0"
- [ ] Generic fallback phrases reappear (confirming rollback worked)
- [ ] All functionality restored to previous state

---

## G) Acceptance Criteria

### P0 Completion ("P0 Done When...")

**Zero-Tolerance Requirements**:
- [ ] **Generic Elimination**: 0 occurrences of "Apply specific content optimization techniques" in any tier
- [ ] **Psychometric Block**: 0 occurrences of trait words (conscientiousness, extraversion, neuroticism, agreeableness, openness) in counterfactual content
- [ ] **Persona Removal**: 0 occurrences of "Parents:" in platform advice
- [ ] **Determinism Preserved**: Same input produces byte-identical stratified output across 3 runs
- [ ] **Structure Unchanged**: JSON schema validation passes with zero contract changes

### P1 Completion ("P1 Done When..." - AFTER P0)

**Quality Improvements**:
- [ ] **Procedural Experiments**: ≥ 80% of Tier 3 items follow "Step 1/2/3" format when experiments are generated
- [ ] **Statistics Gating**: Factual content gets statistics suggestions, opinion content gets example suggestions
- [ ] **Content Classification**: Basic keyword heuristic successfully distinguishes factual vs opinion content ≥ 70% accuracy on test corpus

### Technical Acceptance

**Non-Functional Requirements**:
- [ ] **Zero Regressions**: All existing tests pass without modification
- [ ] **Performance Maintained**: Response time increase ≤ 5% from baseline
- [ ] **Rollback Tested**: Rollback process verified on staging environment
- [ ] **Documentation**: Implementation changes documented for maintenance

### Emergency Rollback Triggers

**Automatic Rollback Conditions**:
- Any P0 violation detected in production (generic fallback, psychometric terms, persona injection)
- Response time degradation > 20%
- Error rate increase > 3%
- Contract structure validation failures

---

**Plan Status**: Ready for P0 Implementation
**Risk Level**: MINIMAL (rendering layer only, deterministic replacements)
**Implementation Complexity**: LOW (3 simple string replacements)
**Rollback Confidence**: HIGH (git revert, no infrastructure changes)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
