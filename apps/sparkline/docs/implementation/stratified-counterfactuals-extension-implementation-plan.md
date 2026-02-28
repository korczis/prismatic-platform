# STRATIFIED COUNTERFACTUALS EXTENSION - IMPLEMENTATION PLAN

**Generated**: 2026-01-19
**Status**: COMMIT-READY IMPLEMENTATION PLAN
**Scope**: Add-only, feature-flagged extension for Stratified Counterfactual Model (Variant B)
**Goal**: Zero regression risk, backward-compatible extension to existing JSON contract

---

## 1. Summary

### What Will Be Added

- **Single new extension field**: `extensions.counterfactuals` with stratified model output
- **Feature flag control**: Environment variable `STRATIFIED_COUNTERFACTUALS=true/false`
- **Post-processing approach**: Compute from existing analysis JSON, no changes to core engine
- **Safe extension pattern**: Following existing `extensions.decision_layer` architecture

### What Will NOT Change

- **All existing fields preserved**: `analysis`, `counterfactuals`, `counterfactuals_all`, `platform_intelligence`, `analysis_traits`, `meta`, `extensions.decision_layer`, `interpretation`
- **No engine modifications**: Existing `CounterfactualEngine` untouched
- **No canonical decision logic changes**: `analysis.decision` remains authoritative
- **No UI modifications**: Extension for API consumers only
- **No response structure changes**: Extension only added when enabled, completely omitted when disabled

### Why This Avoids Regression/Debugging Hell

1. **Add-only principle**: Existing JSON structure 100% preserved
2. **Feature flag safety**: Instant disable via environment variable
3. **Post-processing approach**: No interference with core analysis pipeline
4. **Extension pattern**: Proven architecture already used for `decision_layer`
5. **Golden compliance**: Extension added after golden field validation
6. **Deterministic testing**: Automated verification that only extension key differs

---

## 2. Evidence: Where the Response JSON is Assembled

### Primary Assembly Location

**File**: `/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline_web/controllers/api/v1/analysis_json.ex`

**Key Functions**:

#### Canonical Response Entry Point
- **Lines 43-52**: `canonical/1` function - main entry for JWT responses
- **Line 48**: `enforce_golden_compliance/2` - processes existing result_data
- **Line 51**: `add_decision_layer_extension/3` - adds extensions

#### Extension Addition Pattern
- **Lines 1490-1520**: `add_decision_layer_extension/3` - existing extension pattern
- **Lines 1515-1519**: Extension merge logic:
```elixir
existing_extensions = Map.get(response, "extensions", %{})
updated_extensions = Map.put(existing_extensions, "decision_layer", decision_layer_data)
Map.put(response, "extensions", updated_extensions)
```

#### Golden Field Structure
- **Lines 181-183**: Golden keys including `"extensions"`
- **Line 181**: `golden_keys = ["meta", "analysis", "analysis_traits", "platform_intelligence", "interpretation", "counterfactuals", "counterfactuals_all", "explanations", "debug_available", "extensions"]`

### Response Flow Architecture

```
analysis_controller.ex:947 → render(:canonical, analysis: updated_analysis, conn: conn)
    ↓
analysis_json.ex:43 → canonical/1
    ↓
analysis_json.ex:48 → enforce_golden_compliance/2 (base response)
    ↓
analysis_json.ex:51 → add_decision_layer_extension/3 (add extensions)
    ↓
Final JSON Response
```

---

## 3. Feature Flag Plan

### Flag Configuration

**Flag Name**: `STRATIFIED_COUNTERFACTUALS`
**Type**: Environment Variable
**Values**: `"true"` (enabled) | `"false"` (disabled) | unset (disabled)

### Reading Logic

**Location**: New function `stratified_counterfactuals_enabled?/1` in `analysis_json.ex`

**Implementation Pattern** (following existing `decision_layer_enabled` logic):
```elixir
defp stratified_counterfactuals_enabled?(assigns) do
  conn = Map.get(assigns, :conn)

  cond do
    # No conn provided - check environment
    is_nil(conn) ->
      System.get_env("STRATIFIED_COUNTERFACTUALS") == "true"

    # Conn provided - check both environment and any future dynamic configs
    true ->
      System.get_env("STRATIFIED_COUNTERFACTUALS") == "true"
  end
end
```

### Default Behavior

- **Default**: `false` (disabled) - no environment variable or any value other than `"true"`
- **When disabled**: `extensions.counterfactuals` completely omitted from response
- **When enabled**: `extensions.counterfactuals` added to response for completed analyses

### Instant Disable Mechanism

**Emergency disable**: Set environment variable to any value except `"true"`
```bash
# Disable immediately
export STRATIFIED_COUNTERFACTUALS=false
# or
export STRATIFIED_COUNTERFACTUALS=disabled
# or
unset STRATIFIED_COUNTERFACTUALS
```

**No application restart required** - reads environment variable on each request.

---

## 4. Extension Contract (Exact JSON Shape)

### When Enabled (STRATIFIED_COUNTERFACTUALS=true)

```json
{
  "meta": { /* existing meta unchanged */ },
  "analysis": { /* existing analysis unchanged */ },
  "analysis_traits": { /* existing traits unchanged */ },
  "platform_intelligence": { /* existing platform_intelligence unchanged */ },
  "interpretation": { /* existing interpretation unchanged */ },
  "counterfactuals": [ /* existing counterfactuals unchanged */ ],
  "counterfactuals_all": [ /* existing counterfactuals_all unchanged */ ],
  "explanations": { /* existing explanations unchanged */ },
  "debug_available": false,
  "extensions": {
    "decision_layer": { /* existing decision_layer if enabled */ },
    "counterfactuals": {
      "version": "v1",
      "stratified": {
        "tier_1": [
          {
            "id": "tier1_format_optimization",
            "description": "Add bullet points to improve readability structure",
            "category": "structural",
            "tier": 1,
            "confidence": 0.85,
            "effort": "low",
            "expected_impact": "medium",
            "implementation": "Convert key points to • bullet format for enhanced scanning",
            "source_signals": null
          },
          {
            "id": "tier1_hashtag_optimization",
            "description": "Add 2-3 relevant hashtags for platform discovery",
            "category": "format",
            "tier": 1,
            "confidence": 0.80,
            "effort": "low",
            "expected_impact": "medium",
            "implementation": "Append #TechInnovation #AI #StartupLife based on content themes",
            "source_signals": null
          }
        ],
        "tier_2": [
          {
            "id": "tier2_expertise_boost",
            "description": "Strengthen expertise demonstration through authoritative sources",
            "category": "trait_based",
            "tier": 2,
            "confidence": 0.75,
            "effort": "medium",
            "expected_impact": "high",
            "implementation": "Reference specific industry reports or cite recognized authorities in the field",
            "source_signals": {
              "trait_name": "expertise_demonstration",
              "current_score": 0.6,
              "target_score": 0.75,
              "improvement_delta": 0.15
            }
          },
          {
            "id": "tier2_platform_linkedin_optimization",
            "description": "Enhance professional framing for LinkedIn audience",
            "category": "platform_strategic",
            "tier": 2,
            "confidence": 0.70,
            "effort": "medium",
            "expected_impact": "high",
            "implementation": "Emphasize business impact and professional development angle",
            "source_signals": {
              "gate_name": "linkedin_professional_gate",
              "current_probability": 0.45,
              "target_probability": 0.65,
              "improvement_needed": 0.20
            }
          }
        ],
        "tier_3": [
          {
            "id": "tier3_audience_pivot",
            "description": "Reframe for entrepreneurial audience instead of general tech users",
            "category": "cross_platform",
            "tier": 3,
            "confidence": 0.60,
            "effort": "high",
            "expected_impact": "high",
            "implementation": "Focus on business model implications and startup ecosystem relevance",
            "source_signals": null
          }
        ],
        "all": [
          /* All tier_1, tier_2, tier_3 counterfactuals combined */
        ]
      },
      "debug": {
        "generation_method": "post_processing_stratified_v1",
        "signal_sources": {
          "traits_available": ["expertise_demonstration", "resilience_display", "authority_signals"],
          "gates_analyzed": ["linkedin_professional_gate", "twitter_engagement_gate"],
          "psychological_triggers": ["social_proof", "authority"]
        },
        "filtering_applied": {
          "canonical_decision": "revise_content",
          "language_compliance": "quality_focused_language_enforced",
          "deduplication_threshold": 0.70
        },
        "tier_distribution": {
          "tier_1_count": 2,
          "tier_2_count": 2,
          "tier_3_count": 1,
          "total_count": 5
        }
      }
    }
  }
}
```

### When Disabled (STRATIFIED_COUNTERFACTUALS=false or unset)

```json
{
  "meta": { /* existing meta unchanged */ },
  "analysis": { /* existing analysis unchanged */ },
  "analysis_traits": { /* existing traits unchanged */ },
  "platform_intelligence": { /* existing platform_intelligence unchanged */ },
  "interpretation": { /* existing interpretation unchanged */ },
  "counterfactuals": [ /* existing counterfactuals unchanged */ ],
  "counterfactuals_all": [ /* existing counterfactuals_all unchanged */ ],
  "explanations": { /* existing explanations unchanged */ },
  "debug_available": false,
  "extensions": {
    "decision_layer": { /* existing decision_layer if enabled */ }
    /* NO counterfactuals key - completely omitted */
  }
}
```

**Critical**: When disabled, `extensions.counterfactuals` key is **completely omitted**, not set to `null` or `{}`.

---

## 5. Stratification Logic (Deterministic Steps)

### Post-Processing Pipeline

**Input Sources** (from existing response JSON):
1. **Canonical Decision**: `analysis.decision`
2. **Existing Counterfactuals**: `counterfactuals` and `counterfactuals_all`
3. **Traits Data**: `analysis_traits.*`
4. **Platform Gates**: `platform_intelligence.decision_gates.*`

### Step 1: Candidate Generation

**From Existing Counterfactuals**:
- Extract all counterfactuals from `counterfactuals` array
- Extract additional counterfactuals from `counterfactuals_all` if available
- Normalize structure to consistent internal format

**From Signal Data**:
- **Traits**: For each trait in `analysis_traits` with score 0.4-0.8, generate improvement counterfactual
- **Platform Gates**: For each gate in `platform_intelligence.decision_gates` with probability 0.3-0.7, generate optimization counterfactual
- **Psychological**: Generate psychological trigger counterfactuals based on content analysis (hardcoded patterns)

### Step 2: Canonical Decision Filtering

**Language Compliance Rules**:
```
IF analysis.decision == "do_not_post":
  ALLOW: strengthen, improve, address, enhance, refine, clarify
  REJECT: maximize, optimize, boost, viral, growth-hack

IF analysis.decision == "revise_content":
  ALLOW: clarify, enhance, refine, adjust, modify
  REJECT: maximize engagement, viral optimization

IF analysis.decision == "post":
  ALLOW: all language types
```

### Step 3: Tier Assignment

**Tier 1 Rules** (Fundamentals):
- Confidence ≥ 0.80 AND Effort ≤ 0.3
- Categories: format, structure, tone, timing, hashtag
- Must be universally applicable
- **Target**: 2-3 counterfactuals

**Tier 2 Rules** (Strategic):
- Has signal attachment (trait/gate/psychological) AND Confidence ≥ 0.60
- Categories: trait_based, platform_strategic, psychological
- Must reference specific measured signals
- **Target**: 2-4 counterfactuals

**Tier 3 Rules** (Experimental):
- Estimated_impact ≥ 1.3 OR transformational = true
- Categories: cross_platform, distributional, major structural changes
- **Target**: 1-3 counterfactuals

### Step 4: Count & Diversity Rules

**Hard Constraints**:
- **Total**: 6-9 counterfactuals exactly
- **Categories**: ≥3 distinct categories represented
- **Headlines**: ≤1 headline-type counterfactual
- **Tier Distribution**: Tier 1 (2-3) + Tier 2 (2-4) + Tier 3 (1-3) = 6-9

**Selection Algorithm**:
1. Sort by priority_score (impact × confidence × canonical_alignment × diversity_bonus)
2. Select highest scoring while enforcing constraints
3. If tier quotas not met, force-select from under-represented tiers

### Step 5: Intent Deduplication

**Semantic Similarity Threshold**: 70%
**Deduplication Logic**:
1. Group counterfactuals by semantic intent
2. Within each group, keep highest priority_score
3. Reject any counterfactual >70% similar to higher-ranked counterfactual

### Step 6: Signal Wiring for Tier 2

**Trait-Based Signals**:
```json
"source_signals": {
  "trait_name": "expertise_demonstration",
  "current_score": 0.6,
  "target_score": 0.75,
  "improvement_delta": 0.15
}
```

**Platform Gate Signals**:
```json
"source_signals": {
  "gate_name": "linkedin_professional_gate",
  "current_probability": 0.45,
  "target_probability": 0.65,
  "improvement_needed": 0.20
}
```

### Step 7: Safe Degradation

**If Traits Missing**: Use psychological triggers instead for Tier 2
**If Gates Missing**: Use platform best practices with reduced confidence
**If Too Few Candidates**:
1. Expand Tier 1 with formatting variations
2. Relax Tier 2 confidence threshold to 0.5
3. Add generic but safe counterfactuals with degradation warning

**Never Compromise**: Canonical decision supremacy, count boundaries (6-9), language safety

---

## 6. Integrity Verification (Critical)

### Automated Test Strategy

**Test Location**: `test/sparkline_web/controllers/api/v1/analysis_json_test.exs`

### Test 1: Extension Disabled Verification

```elixir
describe "stratified counterfactuals extension disabled" do
  test "response identical when STRATIFIED_COUNTERFACTUALS=false" do
    # Setup
    analysis = create_completed_analysis_with_counterfactuals()
    System.put_env("STRATIFIED_COUNTERFACTUALS", "false")

    # Generate responses
    response_with_flag_disabled = render_canonical(analysis)
    System.delete_env("STRATIFIED_COUNTERFACTUALS")
    response_without_flag = render_canonical(analysis)

    # Verify identical
    assert response_with_flag_disabled == response_without_flag
    refute Map.has_key?(response_with_flag_disabled["extensions"] || %{}, "counterfactuals")
  end
end
```

### Test 2: Extension Enabled Verification

```elixir
describe "stratified counterfactuals extension enabled" do
  test "response identical except for extensions.counterfactuals when enabled" do
    # Setup
    analysis = create_completed_analysis_with_counterfactuals()

    # Generate responses
    System.delete_env("STRATIFIED_COUNTERFACTUALS")
    baseline_response = render_canonical(analysis)

    System.put_env("STRATIFIED_COUNTERFACTUALS", "true")
    extended_response = render_canonical(analysis)

    # Extract extension for comparison
    {extended_without_counterfactuals_ext, counterfactuals_ext} =
      Map.pop(extended_response["extensions"] || %{}, "counterfactuals")

    expected_baseline = Map.put(baseline_response, "extensions", extended_without_counterfactuals_ext)

    # Verify baseline identical
    assert expected_baseline == baseline_response

    # Verify extension present and valid
    assert counterfactuals_ext != nil
    assert counterfactuals_ext["version"] == "v1"
    assert Map.has_key?(counterfactuals_ext, "stratified")
    assert is_list(counterfactuals_ext["stratified"]["tier_1"])
    assert is_list(counterfactuals_ext["stratified"]["tier_2"])
    assert is_list(counterfactuals_ext["stratified"]["tier_3"])
  end
end
```

### Test 3: Determinism Verification

```elixir
test "stratified extension deterministic for identical input" do
  analysis = create_completed_analysis_with_counterfactuals()
  System.put_env("STRATIFIED_COUNTERFACTUALS", "true")

  response_1 = render_canonical(analysis)
  response_2 = render_canonical(analysis)

  # Verify identical extension output
  ext_1 = response_1["extensions"]["counterfactuals"]
  ext_2 = response_2["extensions"]["counterfactuals"]

  assert ext_1 == ext_2
end
```

### Passing Diff Criteria

**Only allowed difference**: Presence/absence of `extensions.counterfactuals` key
**All other fields**: Must be byte-for-byte identical
**Extensions object**: May exist or be created, but other extension keys unchanged

### Comparison Logic

```elixir
defp assert_identical_except_stratified_extension(baseline, extended) do
  # Remove stratified extension for comparison
  {extended_without_ext, stratified_ext} =
    get_and_remove_nested(extended, ["extensions", "counterfactuals"])

  # Verify baseline identical to extended without the extension
  assert baseline == extended_without_ext

  # Verify extension structure if present
  if stratified_ext do
    assert_valid_stratified_extension_structure(stratified_ext)
  end
end
```

---

## 7. Rollout / Ops Plan

### Staging Rollout Steps

**Phase 1: Code Deployment**
1. Deploy code to staging with `STRATIFIED_COUNTERFACTUALS=false` (disabled)
2. Verify all existing tests pass
3. Verify existing API responses unchanged using Swagger UI

**Phase 2: Feature Validation**
1. Enable feature: `export STRATIFIED_COUNTERFACTUALS=true`
2. Test via Swagger UI at `/api/v1/analyze_jwt`
3. Verify response has `extensions.counterfactuals` with valid structure
4. Verify all existing fields unchanged

**Phase 3: A/B Verification**
1. Test same input with feature disabled/enabled
2. Verify diff shows only `extensions.counterfactuals` difference
3. Run automated diff tests to confirm no regressions

### Swagger/UI Verification

**Test Endpoint**: `POST /api/v1/analyze_jwt`

**Sample Request**:
```json
{
  "content": "Launching our AI-powered analytics platform today! This will revolutionize how startups track their metrics.",
  "platform": "x"
}
```

**Verification Checklist**:
- [ ] Response has exact same `meta`, `analysis`, `platform_intelligence` fields
- [ ] `counterfactuals` and `counterfactuals_all` arrays unchanged
- [ ] `extensions.counterfactuals` present only when feature enabled
- [ ] `extensions.counterfactuals.version` equals `"v1"`
- [ ] Tier arrays contain 6-9 total counterfactuals with valid structure

### Rollback Procedure

**Instant Rollback**:
```bash
# Disable immediately without code deploy
export STRATIFIED_COUNTERFACTUALS=false
# or
unset STRATIFIED_COUNTERFACTUALS
```

**Verification**: Call API endpoint and confirm `extensions.counterfactuals` key absent

**Emergency Rollback**: If critical issues, deploy previous code version, but environment variable should provide instant mitigation.

### Production Deployment

1. Deploy to production with feature disabled (`STRATIFIED_COUNTERFACTUALS=false`)
2. Monitor for 24 hours to ensure no regressions
3. Enable feature for small percentage of traffic
4. Gradual rollout with monitoring at each step
5. Full enablement only after validation complete

---

## 8. Risks & Open Questions

### Real Risks

#### Blocking Risks
**None identified** - Add-only extension with feature flag provides safety.

#### Non-Blocking Risks

1. **Performance Impact (LOW)**
   - **Risk**: Post-processing adds ~50-100ms latency
   - **Mitigation**: Only runs when feature enabled, optimize stratification algorithm
   - **Monitoring**: Track response time percentiles

2. **Memory Usage (LOW)**
   - **Risk**: Additional JSON payload size (~2-5KB per response)
   - **Mitigation**: Only for enabled feature, debug section optional
   - **Monitoring**: Track response payload sizes

3. **Signal Data Availability (MEDIUM)**
   - **Risk**: Traits or platform gates missing in some analyses
   - **Mitigation**: Graceful degradation to psychological/format counterfactuals
   - **Monitoring**: Track degradation rate

4. **Semantic Similarity False Positives (LOW)**
   - **Risk**: 70% similarity threshold too aggressive/lenient
   - **Mitigation**: Tunable threshold, monitor user feedback
   - **Monitoring**: Track counterfactual diversity metrics

### Open Questions

#### Parameters Requiring Tuning
- **Similarity threshold**: 70% vs 60-80% range
- **Confidence thresholds**: Tier 1 (0.80) vs 0.75-0.85 range
- **Trait improvability range**: 0.4-0.8 vs 0.3-0.9 range

#### Implementation Decisions
- **Caching strategy**: Cache stratified results per analysis or compute fresh each time
- **Error handling**: How to handle malformed existing counterfactuals
- **Debug section**: Always include or only when debug_available=true

#### Future Considerations
- **Migration path**: Eventually replace existing `counterfactuals` with stratified version
- **Performance optimization**: Async computation, response streaming
- **A/B testing**: Framework for comparing stratified vs existing counterfactual effectiveness

### Required Pre-Implementation Decisions

1. **Confirm similarity threshold**: 70% (recommended) vs alternative
2. **Confirm confidence thresholds**: Current proposal vs more conservative
3. **Define caching policy**: Fresh computation (recommended) vs caching strategy
4. **Finalize debug section behavior**: Optional vs always included

**Recommendation**: Start with proposed defaults, implement tuning mechanism, adjust based on production data.

---

**IMPLEMENTATION READY**: All analysis complete, exact implementation locations identified, safety measures defined. Ready for developer handoff and coding phase.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
