# Stratified Counterfactuals P0/P1 Fix Plan - Engine v1.5.1

**Date**: 2026-01-20
**Current Version**: v1.5.0
**Target Version**: v1.5.1
**Classification**: Behavioral Fix (Zero Contract Changes)

## A) Executive Summary

### What Will Change (Behavior Only)
- **Tier 1 Generic Elimination**: Replace "Apply specific content optimization techniques" with concrete, content-anchored advice
- **Psychometric Language Barrier**: Prevent trait names (conscientiousness, neuroticism, etc.) from appearing in user-facing content
- **Platform Template Contextualization**: Remove hardcoded "Parents:" examples unless derived from input text
- **Tier 3 Proceduralization**: Convert abstract experiments to concrete 2-3 step procedures
- **Statistics Suggestion Gating**: Apply content-type heuristic to prevent over-recommendation for opinion posts

### What Will NOT Change
- **Contract Shape**: `extensions.counterfactuals.stratified.{all, tier_1, tier_2, tier_3}` structure unchanged
- **JSON Schema**: All existing fields, types, data structures preserved
- **Deterministic Ordering**: 5-level sort algorithm (ui_priority → tier → impact → confidence → content) maintained
- **Signal Processing**: Internal trait/gate analysis logic unchanged
- **Legacy Fields**: Existing sanitizer module and backward compatibility preserved

### Why This Is Safe/Rollbackable
- **Minimal Blast Radius**: Changes confined to final content generation layer (guardrails)
- **Preserved Infrastructure**: No changes to signal extraction, trait analysis, or JSON assembly
- **Version Gating**: Engine iteration tag allows clean rollback
- **Deterministic Output**: Same logic flows, only content strings improved
- **Non-Breaking**: All existing consumers continue to work identically

---

## B) Evidence & Code Locations

### Search Commands Executed
```bash
# P0 Issue Discovery
rg -n "Apply specific content optimization techniques"
rg -n "Adjust conscientiousness"
rg -n "Parents: What's your biggest challenge"

# Structure Discovery
rg -n "extensions\.counterfactuals\.stratified" -A 3 -B 3
rg -n "tier_[123]" -A 2 -B 2
rg -n -i "(conscientiousness|extraversion|neuroticism|agreeableness|openness)" --type ex
```

### Evidence Table

| Issue | Type | File Path | Function | Line | Code Context |
|-------|------|-----------|----------|------|--------------|
| **P0.1: Generic Fallback** | Tier 1 | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `generate_trait_advice/2` | 1744 | `_ -> "Apply specific content optimization techniques"` |
| **P0.2: Psychometric Leak** | Tier 2 | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `generate_trait_advice/2` | 2045 | `_ -> "Adjust #{trait_name} by adding..."` |
| **P0.3: Template Leak** | Tier 2 | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `generate_enhanced_gate_advice/3` | 2076 | `"facebook" -> "...Parents: What's your biggest challenge..."` |
| **P1.4: Abstract Experiments** | Tier 3 | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `generate_trait_experiment/2` | 2118-2172 | EXPERIMENT generation logic |
| **P1.5: Stats Over-recommendation** | Tier 2 | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `generate_trait_advice/2` | 2042 | `"analytical thinking" -> "Include 2-3 data points..."` |

### Key Functions Flow
1. `add_stratified_counterfactuals_extension/3` (entry point)
2. `select_tier_1_items/2` → `generate_trait_advice/2` (P0.1 location)
3. `select_tier_2_items/2` → `select_trait_based_items/2` → `generate_trait_advice/2` (P0.2 location)
4. `select_tier_2_items/2` → `select_gate_based_items/2` → `generate_enhanced_gate_advice/3` (P0.3 location)
5. `select_tier_3_items/2` → `generate_trait_experiment/2` (P1.4 location)

---

## C) P0 Fixes (Minimal Blast Radius)

### P0.1: Tier 1 Anti-Generic Guardrail

**Intent**: Eliminate generic meta-advice by requiring content-anchored suggestions

**Rule Definition**:
```
BANNED_GENERIC_PATTERNS = [
  "Apply specific content optimization techniques",
  "Use standard optimization",
  "Implement general improvements"
]

IF tier_1_content IN BANNED_GENERIC_PATTERNS THEN
  content_analysis = extract_content_features(original_text)
  IF content_analysis.has_hook THEN
    RETURN generate_hook_specific_advice(content_analysis.hook)
  ELIF content_analysis.has_cta THEN
    RETURN generate_cta_specific_advice(content_analysis.cta)
  ELIF content_analysis.has_structure_issue THEN
    RETURN generate_structure_specific_advice(content_analysis.structure)
  ELSE
    RETURN promote_best_anchored_tier_2_candidate()
  END
END
```

**Implementation Location**: `generate_trait_advice/2` line 1744
- Replace generic fallback `_ ->` case with content-anchored alternatives
- Add `extract_content_features/1` helper function
- Add anchored advice templates

**Edge Cases**:
- Very short content (< 10 words): Focus on clarity/structure advice
- Pure image posts: Generate image description improvements
- No anchored candidates: Use platform-appropriate general structure advice

**Deterministic Ordering Preservation**:
- Content strings change but scoring (delta, confidence) remains identical
- Tie-breaking via lexicographic content ordering still applies
- No changes to ui_priority or tier assignment logic

### P0.2: Psychometric Language Final Barrier

**Intent**: Prevent trait words from ever reaching user-facing content

**Rule Definition**:
```
PSYCHOMETRIC_TERMS = ["conscientiousness", "extraversion", "neuroticism", "agreeableness", "openness", "analytical thinking"]

TRAIT_TO_NEUTRAL_MAP = %{
  "conscientiousness" => "organization",
  "extraversion" => "engagement",
  "neuroticism" => "tone consistency",
  "agreeableness" => "collaborative approach",
  "openness" => "creative formatting"
}

content = generate_advice_content(neutral_category)
ASSERT: NOT contains_any(content, PSYCHOMETRIC_TERMS)
```

**Implementation Location**: `generate_trait_advice/2` line 2045
- Map trait names to neutral categories before content generation
- Add assertion check in content assembly
- Update fallback interpolation to use neutral terms only

**Edge Cases**:
- Unknown trait names: Map to "content_optimization"
- Compound traits: Extract primary trait for mapping
- Nested trait structures: Apply mapping recursively

**Deterministic Ordering Preservation**:
- Signal processing unchanged (traits remain in signal_key/signal_source)
- Only content strings affected, not scoring logic
- Lexicographic ordering may change but deterministically

### P0.3: Platform Example De-templating

**Intent**: Remove hardcoded persona examples unless derived from input content

**Rule Definition**:
```
BANNED_PERSONAS = ["Parents:", "Moms:", "Dads:", "Students:", "Professionals:"]

content_entities = extract_entities(original_text)
platform_context = analyze_platform_appropriateness(content_entities, platform)

IF platform_context.has_relevant_entities THEN
  generate_contextual_advice(platform_context.entities, platform)
ELSE
  generate_platform_advice_without_examples(platform)
END

ASSERT: NOT contains_any(content, BANNED_PERSONAS) UNLESS present_in_original_text
```

**Implementation Location**: `generate_enhanced_gate_advice/3` line 2076
- Add `extract_entities/1` for people/topic detection
- Replace hardcoded examples with entity-derived or generic platform advice
- Add assertion check for persona injection

**Edge Cases**:
- No detectable entities: Use platform-generic advice without personas
- Multiple entities: Choose most contextually relevant
- Platform mismatch: Default to platform-appropriate generic advice

**Deterministic Ordering Preservation**:
- Platform gate scoring logic unchanged
- Content modifications don't affect impact/confidence calculations
- Same tie-breaking rules apply

---

## D) P1 Fixes (Quality Upgrades)

### P1.4: Tier 3 Proceduralization

**Intent**: Convert abstract experiments to concrete 2-3 step procedures

**Rule Definition**:
```
FORMAT: "EXPERIMENT: [Goal] - Step 1: [Action]. Step 2: [Action]. Step 3: [Measure]."

REQUIREMENTS:
- Exactly 2-3 steps
- Each step actionable (verb-based)
- Final step measurement/evaluation
- No numeric performance promises
- Default to low-effort (<15 min implementation)
```

**Implementation Location**: `generate_trait_experiment/2` lines 2118-2172
- Replace abstract experiment descriptions with step templates
- Add procedural templates for common experiment types
- Ensure measurement step always included

**Edge Cases**:
- Complex experiments: Break into multiple simple procedures
- High-effort experiments: Gate behind high signal_value threshold
- Unclear measurements: Default to "observe engagement response"

### P1.5: Content-Type-Gated Statistics

**Intent**: Apply statistics suggestions only to factual/claim-heavy content

**Rule Definition**:
```
content_type = detect_content_type(original_text)
contains_claims = has_factual_assertions(original_text)

IF content_type IN ["factual", "educational", "research"] AND contains_claims THEN
  "Include 2-3 data points or statistics with sources"
ELIF content_type IN ["opinion", "personal", "story"] THEN
  "Include concrete examples or specific definitions"
ELSE
  "Add supporting evidence appropriate to content type"
END
```

**Implementation Location**: `generate_trait_advice/2` line 2042
- Add `detect_content_type/1` function with basic heuristics
- Add `has_factual_assertions/1` for claim detection
- Replace blanket statistics advice with content-type alternatives

**Edge Cases**:
- Ambiguous content type: Default to example-based advice
- Mixed content types: Use primary type for decision
- Very short content: Skip complex evidence suggestions

---

## E) Test Plan (Regression Prevention)

### Unit Tests (Table-Driven)

**File**: `test/sparkline_web/controllers/api/v1/stratified_counterfactuals_p0_p1_test.exs`

| Test Case | Input | Expected Behavior | Assertion |
|-----------|--------|-------------------|-----------|
| **P0.1: No Generic Fallbacks** | Unknown trait type | No banned phrases in tier_1 | `refute String.contains?(content, "Apply specific content")` |
| **P0.2: Psychometric Barrier** | Conscientiousness trait | No trait words in content | `refute String.contains?(content, "conscientiousness")` |
| **P0.3: No Persona Injection** | LinkedIn content + Facebook platform | No "Parents:" unless in input | `refute String.contains?(content, "Parents:")` |
| **P1.4: Procedural Experiments** | Tier 3 generation | Contains step pattern | `assert String.contains?(content, "Step 1:")` |
| **P1.5: Stats Gating** | Opinion content | No statistics recommendation | `refute String.contains?(content, "2-3 data points")` |

**Negative Tests**:
| Test Case | Input | Expected Behavior | Assertion |
|-----------|--------|-------------------|-----------|
| **Empty Content** | `%{content: ""}` | Graceful degradation | `assert is_list(result)` |
| **Missing Signals** | `%{analysis_traits: nil}` | Default handling | `assert not Enum.empty?(tier_1_items)` |
| **Invalid Platform** | `%{platform: "invalid"}` | Platform fallback | `assert is_binary(gate_advice)` |

### Golden Snapshot Tests

**File**: `test/sparkline_web/controllers/api/v1/stratified_counterfactuals_golden_v151_test.exs`

| Content Type | Platform | Description | Expected Behavior |
|-------------|----------|-------------|-------------------|
| Personal story | LinkedIn | Career journey (150 words) | Anchored tier-1, no psychometric terms |
| Analytical | LinkedIn | Business analysis (250 words) | Stats suggested for factual claims |
| Hot take | Facebook | Political opinion (100 words) | Examples vs stats, no "Parents:" |
| Short post | Instagram | Photo caption (25 words) | Structure-focused tier-1 |
| Weak hook | LinkedIn | Generic opening (75 words) | Hook-specific improvement advice |
| Question-led | Facebook | Discussion starter (50 words) | CTA-focused tier-1 |

**Snapshot Focus**: Only `extensions.counterfactuals.stratified.{all, tier_1, tier_2, tier_3}` fields

### Determinism Tests

```elixir
test "same input produces identical output across multiple runs" do
  input = %{content: "AI will transform business", platform: "linkedin"}

  result_1 = analyze_content(input)
  result_2 = analyze_content(input)
  result_3 = analyze_content(input)

  assert result_1.extensions.counterfactuals.stratified == result_2.extensions.counterfactuals.stratified
  assert result_2.extensions.counterfactuals.stratified == result_3.extensions.counterfactuals.stratified
end
```

### Sensitivity Tests

```elixir
test "micro-edits produce proportional changes" do
  original = %{content: "AI will transform business", platform: "linkedin"}
  modified = %{content: "AI will transform businesses", platform: "linkedin"}

  result_1 = analyze_content(original)
  result_2 = analyze_content(modified)

  # Should differ by at most 1-2 advice items, not complete regeneration
  diff_count = count_content_differences(result_1, result_2)
  assert diff_count <= 2
end
```

### Ordering Tests

```elixir
test "deterministic ordering preserved after content changes" do
  input = %{content: "Test content", platform: "linkedin"}

  result = analyze_content(input)
  all_items = result.extensions.counterfactuals.stratified.all

  # Verify sort order: ui_priority → tier → impact → confidence → content
  sorted_items = Enum.sort_by(all_items, fn item ->
    ui_priority = item["ui_priority"] || 999
    tier_order = tier_to_number(item["tier"])
    impact = -(item["delta"] || item["improvement_potential"] || 0.0)
    confidence = -(item["confidence"] || 0.0)
    content = item["content"] || ""

    {ui_priority, tier_order, impact, confidence, content}
  end)

  assert all_items == sorted_items
end
```

---

## F) Versioning & Rollback Plan

### Version Label: v1.5.1

**Where Surfaced**:
- `extensions.counterfactuals.version` field (line 1618 in analysis_json.ex)
- Updated from "v1.5.0" to "v1.5.1"
- Release note: "Behavioral improvements: concrete tier-1 advice, psychometric language elimination, contextual platform examples"

### Rollback Steps

**Option 1: Git Commit Revert**
```bash
# Identify commit hash for v1.5.1 changes
git log --oneline --grep="v1.5.1"

# Revert to previous working state
git revert <commit-hash>

# Deploy reverted version
fly deploy --app sparkline-staging --remote-only
```

**Option 2: Feature Flag Toggle** (if existing flag system present)
```elixir
# In analysis_json.ex, wrap new logic:
if stratified_counterfactuals_v151_enabled?() do
  # New P0/P1 fixed behavior
else
  # Original v1.5.0 behavior
end
```

**Staging Verification Checklist**:
- [ ] Version field shows expected value (v1.5.0 for rollback, v1.5.1 for deployment)
- [ ] No compilation errors or warnings
- [ ] Test suite passes completely
- [ ] Sample API calls return expected structure
- [ ] Golden test snapshots match expected format
- [ ] No generic fallback phrases present (v1.5.1) or present (v1.5.0 rollback)

### Emergency Rollback Triggers
- Generic fallback phrases detected in production
- Psychometric language found in content fields
- Response time degradation > 25%
- Error rate increase > 5%
- Contract structure violations

---

## G) Acceptance Checklist

**P0 Completion Criteria**:
- [ ] **Tier 1 Anchoring**: ≥ 95% of golden test corpus produces anchored (non-generic) tier-1 advice
- [ ] **Zero Psychometric Leakage**: 0 occurrences of trait words in ANY counterfactual content across all tiers
- [ ] **Context-Appropriate Platform Examples**: 0 occurrences of "Parents:" unless present in input text
- [ ] **Preserved Determinism**: Same input produces byte-identical output across 3 runs
- [ ] **Preserved Ordering**: Sort algorithm unchanged after content modifications

**P1 Completion Criteria**:
- [ ] **Procedural Experiments**: ≥ 80% of tier-3 items contain step-based procedures when experiments trigger
- [ ] **Statistics Gating**: Opinion/personal content receives example-based advice instead of statistics
- [ ] **Content-Type Detection**: Basic heuristic successfully distinguishes factual vs opinion content
- [ ] **Low-Effort Focus**: Default tier-3 experiments require < 15 minutes implementation time

**Technical Acceptance**:
- [ ] **Zero Regressions**: All existing tests pass without modification
- [ ] **Performance Maintained**: Response time within 10% of baseline
- [ ] **Contract Compliance**: JSON structure validation passes
- [ ] **Rollback Verified**: Rollback process tested successfully on staging

**Quality Gates**:
- [ ] **Code Review**: All changes reviewed for minimal blast radius
- [ ] **Staging Validation**: Full test suite passes on staging environment
- [ ] **Smoke Testing**: Manual verification of 10+ diverse content examples
- [ ] **Documentation**: Implementation notes captured for future maintenance

---

**Plan Status**: Ready for Implementation
**Risk Level**: LOW (minimal blast radius, preserved infrastructure)
**Estimated Implementation**: 3-5 days
**Rollback Time**: < 15 minutes

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
