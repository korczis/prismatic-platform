# Stratified Counterfactuals P0/P1 Behavioral Fix Plan

**Date**: 2026-01-20
**Version**: Contract v1.5.0
**Status**: Planning Phase
**Target**: P0 Critical + P1 Quality Behavioral Issues

## A) Executive Summary

### What Will Change
- **Content Generation Logic**: Replace generic fallbacks with content-aware generation
- **Context Analysis**: Add content type detection (factual/opinion/educational/promotional)
- **Platform Adaptation**: Make platform advice content-contextual instead of hardcoded
- **Tier 1 Anchoring**: Ensure Tier 1 advice references actual post elements (hook/CTA/structure)
- **Psychometric Scrubbing**: Prevent trait language from reaching user-facing content
- **Experiment Proceduralization**: Make Tier 3 experiments concrete 2-3 step procedures

### What Will NOT Change
- **Contract Structure**: `extensions.counterfactuals.stratified.{all, tier_1, tier_2, tier_3}` unchanged
- **Deterministic Ordering**: Existing 5-level sort algorithm preserved
- **JSON Schema**: All existing fields, types, and structure maintained
- **Signal Processing**: Internal trait/gate processing logic unchanged
- **Legacy Compatibility**: Existing sanitizer module remains functional

### Root Cause Analysis
Current system generates advice based on signals (traits, platforms) without analyzing actual content. This leads to:
1. Generic fallbacks ("Apply specific content optimization techniques")
2. Context-inappropriate advice ("Parents: What's your biggest challenge" for LinkedIn)
3. Psychometric language leakage in user-facing text
4. Abstract experiments instead of concrete procedures
5. Over-recommendation of statistics for opinion content

---

## B) Invariants / Non-Regression Guarantees

### Contract Invariants (Must Preserve)
- ✅ `extensions.counterfactuals.stratified` structure unchanged
- ✅ Deterministic ordering: ui_priority → tier → impact → confidence → content
- ✅ `no_psychometric_language: true` enforcement
- ✅ `no_percentage_claims: true` enforcement
- ✅ `tier_1_format: concrete_actionable_free_of_numeric_claims` compliance
- ✅ Tier count consistency: `all.length = tier_1.length + tier_2.length + tier_3.length`
- ✅ EXPERIMENT prefix requirement for all Tier 3 items

### Technical Invariants
- ✅ Function signatures in `analysis_json.ex` unchanged
- ✅ Existing test suite passes (no regressions)
- ✅ Response time performance maintained
- ✅ Memory usage not increased beyond 10%
- ✅ All sanitizer module functionality preserved

### Behavioral Invariants
- ✅ Same content analyzed 3x produces identical output (determinism)
- ✅ Micro-edits produce small, proportional changes (sensitivity)
- ✅ Empty content never produces advice (graceful degradation)

---

## C) Proposed Behavior-Level Fixes

### P0 Fix #1: Tier 1 Anti-Generic Guardrail

**Intent**: Eliminate generic fallbacks by requiring content-anchored advice
**Location**: `generate_concrete_tier1_content/2` in `analysis_json.ex:1722-1746`

**Rule Definition**:
```
IF counterfactual_type NOT IN known_types THEN
  content_analysis = extract_content_features(original_text)
  IF content_analysis.has_hook THEN
    generate_hook_specific_advice(content_analysis.hook_text)
  ELIF content_analysis.has_cta THEN
    generate_cta_specific_advice(content_analysis.cta_text)
  ELIF content_analysis.has_structure_issue THEN
    generate_structure_specific_advice(content_analysis.structure)
  ELSE
    REJECT tier_1_candidate (do not include in output)
  END
END
```

**Implementation Points**:
- Add `extract_content_features/1` function to analyze text for hooks, CTAs, structure
- Replace generic fallback with content-specific templates
- Add rejection mechanism for unanchored advice

**Failure Cases**:
- Very short content (< 10 words): Gracefully omit Tier 1 advice
- Pure image posts: Focus on image description techniques
- Abstract/philosophical content: Generate clarity/structure advice

### P0 Fix #2: Psychometric Language Final Barrier

**Intent**: Prevent trait language from ever reaching content field
**Location**: `generate_enhanced_trait_advice/3` in `analysis_json.ex:2020-2027`

**Rule Definition**:
```
psychometric_terms = ["conscientiousness", "extraversion", "neuroticism", "agreeableness", "openness"]
trait_to_action_map = %{
  "conscientiousness" => "organization_techniques",
  "extraversion" => "engagement_amplification",
  "neuroticism" => "tone_stabilization",
  "agreeableness" => "collaborative_framing",
  "openness" => "creative_formatting"
}

content = generate_action_advice(trait_to_action_map[trait_name])
ASSERT: NOT contains_any(content, psychometric_terms)
```

**Implementation Points**:
- Map all trait names to action-oriented categories pre-generation
- Generate content using action categories, not trait names
- Add assertion check before content assignment

**Failure Cases**:
- Unknown trait names: Map to "content_optimization" action category
- Compound traits: Take primary trait for mapping

### P0 Fix #3: Platform Context-Driven Examples

**Intent**: Generate platform advice based on actual content, not hardcoded templates
**Location**: `generate_enhanced_gate_advice/3` in `analysis_json.ex:2075-2076`

**Rule Definition**:
```
content_entities = extract_entities(original_text) // people, topics, scenarios
platform_context = analyze_platform_fit(content_entities, platform)

IF platform_context.has_relevant_entities THEN
  generate_contextual_advice(platform_context.entities, platform)
ELIF platform_context.content_type IN ["educational", "professional"] THEN
  generate_professional_platform_advice(platform)
ELSE
  generate_generic_platform_advice(platform) // NO hardcoded personas
END

ASSERT: NOT contains(content, ["Parents:", "Moms:", "Dads:", "Students:"]) UNLESS present_in_original_text
```

**Implementation Points**:
- Add `extract_entities/1` for people/topic detection
- Add `analyze_platform_fit/2` for content-platform matching
- Replace hardcoded examples with entity-derived examples
- Add blacklist assertion for persona injection

**Failure Cases**:
- No detectable entities: Use platform-generic advice without examples
- Multiple entities: Choose most prominent for example generation

### P1 Fix #4: Tier 3 Proceduralization

**Intent**: Make experiments concrete 2-3 step procedures instead of abstract concepts
**Location**: `generate_trait_experiment/2` in `analysis_json.ex:2118-2172`

**Rule Definition**:
```
experiment_steps = generate_procedural_experiment(trait_signal, content_type)

FORMAT: "EXPERIMENT: [Goal] - Step 1: [Action]. Step 2: [Action]. Step 3: [Measure]."
REQUIREMENTS:
  - Exactly 2-3 steps
  - Each step is actionable (verb-based)
  - Final step is measurement/evaluation
  - No numeric performance promises
  - Low effort by default (< 15 min implementation)
```

**Implementation Points**:
- Replace abstract experiment descriptions with step procedures
- Add step template generator for common experiment types
- Ensure measurement step is always included
- Limit scope to low-effort changes

**Failure Cases**:
- Complex experiments: Break into multiple simple experiments
- High-effort experiments: Gate behind high signal_value threshold

### P1 Fix #5: Content-Type-Gated Statistics Suggestion

**Intent**: Only suggest statistics for factual/claim-heavy content, not opinions
**Location**: `generate_enhanced_trait_advice/3` analytical thinking branch

**Rule Definition**:
```
content_type = detect_content_type(original_text)

IF content_type IN ["factual", "educational", "research"] AND
   contains_claims(original_text) THEN
  "Include 2-3 data points or statistics with sources"
ELIF content_type IN ["opinion", "personal", "story"] THEN
  "Include concrete examples or specific definitions"
ELSE
  "Add supporting evidence appropriate to content type"
END
```

**Implementation Points**:
- Add `detect_content_type/1` function
- Add `contains_claims/1` for factual claim detection
- Replace blanket statistics advice with content-type-specific alternatives

**Failure Cases**:
- Ambiguous content type: Default to example-based advice
- Mixed content types: Use primary type for decision

---

## D) Test Plan

### Unit Tests (Table-Driven)

**File**: `test/sparkline_web/controllers/api/v1/stratified_counterfactuals_behavioral_test.exs`

| Test Case | Input | Expected Behavior | Assertion |
|-----------|--------|-------------------|-----------|
| **P0 Generic Prevention** | `%{counterfactuals: [%{type: "unknown_type"}]}` | No "Apply specific content" in tier_1 | `refute String.contains?(content, "Apply specific")` |
| **P0 Psychometric Barrier** | Content with conscientiousness trait | No trait words in content | `refute String.contains?(content, "conscientiousness")` |
| **P0 Context Platform** | LinkedIn content + Facebook platform | No "Parents:" in advice | `refute String.contains?(content, "Parents:")` |
| **P1 Experiment Steps** | Any Tier 3 experiment | Contains "Step 1:" pattern | `assert String.contains?(content, "Step 1:")` |
| **P1 Stats Gating** | Opinion-type content | No statistics suggestion | `refute String.contains?(content, "2-3 data points")` |

**Negative Tests**:
| Test Case | Input | Expected Behavior | Assertion |
|-----------|--------|-------------------|-----------|
| **Empty Content** | `%{content: ""}` | Graceful degradation | `assert Enum.empty?(tier_1_items)` |
| **Missing Signals** | `%{analysis_traits: nil}` | No tier_2 items generated | `assert Enum.empty?(tier_2_items)` |
| **Invalid Platform** | `%{platform: "invalid"}` | Default platform handling | `assert is_list(tier_2_items)` |

### Golden Tests (Deterministic Snapshots)

**File**: `test/sparkline_web/controllers/api/v1/stratified_counterfactuals_golden_test.exs`

| Content Type | Platform | Length | Description | Snapshot File |
|-------------|----------|--------|-------------|---------------|
| Short factual | LinkedIn | 50 words | Tech industry stat | `short_factual_linkedin.json` |
| Long opinion | Facebook | 300 words | Political hot-take | `long_opinion_facebook.json` |
| Story/personal | Instagram | 150 words | Personal journey | `story_instagram.json` |
| Educational | LinkedIn | 200 words | Tutorial content | `educational_linkedin.json` |
| Analytical | LinkedIn | 250 words | Business analysis | `analytical_linkedin.json` |
| Promotional | Facebook | 100 words | Product launch | `promotional_facebook.json` |
| Image-only | Instagram | 20 words | Photo caption | `image_instagram.json` |
| Question-based | LinkedIn | 75 words | Discussion starter | `question_linkedin.json` |

**Golden Test Assertions**:
- Exact JSON structure match (order-sensitive)
- Content field exact string match
- No generic fallback phrases present
- Platform advice contextually appropriate

### Sensitivity Tests

**Purpose**: Ensure micro-edits produce proportional changes, not complete regeneration

| Test | Original | Modified | Expected Diff |
|------|----------|----------|---------------|
| **Micro-edit** | "AI will transform business" | "AI will transform businesses" | ≤ 1 advice item change |
| **Add emotion** | "This is good news" | "This is amazing news!" | Tier 2 engagement advice may change |
| **Remove CTA** | "...What do you think?" | "...Interesting development." | Tier 1 CTA advice disappears |

### Regression Tests

**Critical Patterns That Must Never Appear**:

```elixir
describe "regression prevention" do
  test "generic fallbacks never appear" do
    banned_phrases = [
      "Apply specific content optimization",
      "Use standard optimization",
      "Implement general improvements"
    ]

    result = generate_all_test_content_types()
    all_content = extract_all_content_strings(result)

    for phrase <- banned_phrases do
      refute String.contains?(Enum.join(all_content), phrase),
        "Banned phrase '#{phrase}' found in output"
    end
  end

  test "persona injection never occurs without context" do
    non_parenting_content = [
      "Excited about the new AI developments",
      "LinkedIn strategy tips for professionals",
      "Tech industry analysis for 2024"
    ]

    for content <- non_parenting_content do
      result = analyze_content(content, "facebook")
      all_advice = extract_all_content_strings(result)

      refute String.contains?(Enum.join(all_advice), "Parents:"),
        "Parents persona injected for non-parenting content: #{content}"
    end
  end
end
```

---

## E) Observability / Debugging Plan

### Debug Flags (Non-Contract Affecting)

**New Environment Variables**:
```bash
DEBUG_COUNTERFACTUAL_GENERATION=true  # Logs generation decisions
DEBUG_CONTENT_TYPE_DETECTION=true     # Logs content classification
DEBUG_ANTI_GENERIC_CHECKS=true        # Logs generic fallback prevention
```

**Debug Output Location**: `meta.debug.counterfactual_generation` (only when debug flags enabled)

**Debug Information Structure**:
```json
{
  "meta": {
    "debug": {
      "counterfactual_generation": {
        "content_analysis": {
          "detected_type": "opinion",
          "has_hook": true,
          "has_cta": false,
          "entities_found": ["AI", "business"]
        },
        "tier_1_decisions": [
          {
            "original_type": "unknown_type",
            "action": "rejected_generic_fallback",
            "reason": "no_content_anchor_found"
          }
        ],
        "tier_2_filtering": {
          "trait_mappings": {"conscientiousness": "organization_techniques"},
          "platform_context": "professional_linkedin_no_personas"
        }
      }
    }
  }
}
```

### Logging Strategy

**Log Levels**:
- `INFO`: Major generation decisions (tier selections, rejections)
- `DEBUG`: Detailed content analysis results
- `WARN`: Fallback mechanisms triggered
- `ERROR`: Generation failures requiring investigation

**Log Format**:
```
[COUNTERFACTUAL] tier=1 action=reject reason=no_anchor content_hash=abc123
[COUNTERFACTUAL] tier=2 trait=conscientiousness mapped_to=organization action=generated
[COUNTERFACTUAL] platform=facebook context=no_entities action=generic_advice
```

### Performance Monitoring

**New Metrics**:
- `counterfactual.tier_1_rejection_rate` - Rate of Tier 1 rejections due to genericness
- `counterfactual.content_type_detection_latency` - Time to classify content
- `counterfactual.anti_generic_checks_latency` - Time for generic prevention checks

**Alerting Thresholds**:
- Tier 1 rejection rate > 30% = Investigation needed
- Content type detection > 50ms = Performance issue
- Any psychometric language detection in production = P0 alert

---

## F) Rollout Plan

### Phase 1: Implementation (Week 1)
**Target**: Local development + unit tests

1. **Day 1-2**: Implement content analysis functions
   - `extract_content_features/1`
   - `detect_content_type/1`
   - `extract_entities/1`

2. **Day 3-4**: Replace generic fallbacks
   - Update `generate_concrete_tier1_content/2`
   - Add anti-generic guardrails
   - Implement rejection mechanism

3. **Day 5**: Update trait and platform advice generation
   - Modify `generate_enhanced_trait_advice/3`
   - Update `generate_enhanced_gate_advice/3`
   - Add psychometric barrier

**Verification Commands**:
```bash
mix test test/sparkline_web/controllers/api/v1/stratified_counterfactuals_behavioral_test.exs
mix test test/sparkline_web/controllers/api/v1/stratified_counterfactuals_golden_test.exs
```

### Phase 2: Staging Deployment (Week 2)
**Target**: Deploy to staging + comprehensive verification

1. **Deploy to staging**:
```bash
fly deploy --app sparkline-staging --remote-only
```

2. **Swagger UI Verification Steps**:
   - Navigate to: `https://sparkline-staging.fly.dev/api/swagger`
   - Endpoint: `/api/v1/analyze_jwt`
   - Test with P0/P1 problematic content types
   - Verify: No generic fallbacks, no psychometric language, contextual platform advice

3. **curl Verification Commands**:
```bash
# Test factual content (should get statistics advice)
curl -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -d '{"content": "AI productivity increased 40% in Fortune 500 companies", "platform": "linkedin"}'

# Test opinion content (should NOT get statistics advice)
curl -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -d '{"content": "I think AI will change everything about work", "platform": "linkedin"}'

# Test LinkedIn content (should NOT get parenting examples)
curl -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -d '{"content": "Professional networking tips for career growth", "platform": "facebook"}'
```

4. **Expected Response Validation**:
   - Extract `extensions.counterfactuals.stratified.tier_1[*].content`
   - Assert: No "Apply specific content optimization"
   - Extract `extensions.counterfactuals.stratified.tier_2[*].content`
   - Assert: No "conscientiousness", "extraversion", etc.
   - Assert: No "Parents:" unless content is about parenting

### Phase 3: Production Deployment (Week 3)
**Target**: Gradual rollout + monitoring

1. **Feature Flag Rollout**:
   - Start: 10% traffic with `STRATIFIED_COUNTERFACTUALS_V2=true`
   - Monitor: Error rates, response times, behavioral metrics
   - Increase: 25%, 50%, 100% based on success metrics

2. **Success Metrics**:
   - Zero instances of generic fallback phrases
   - Zero instances of psychometric language in content
   - Zero instances of inappropriate platform personas
   - < 5% increase in response latency
   - User feedback: Improved relevance scores

### P0/P1 Acceptance Checklist

**P0 Behavioral Issues** (Must be ZERO):
- [ ] ✅ "Apply specific content optimization techniques" never appears
- [ ] ✅ Psychometric terms ("conscientiousness", etc.) never appear in content
- [ ] ✅ "Parents: What's your biggest challenge" never appears for non-parenting content
- [ ] ✅ Platform advice is contextually appropriate
- [ ] ✅ Tier 1 advice references actual post elements

**P1 Quality Upgrades** (Must be improved):
- [ ] ✅ Tier 3 experiments are 2-3 concrete steps
- [ ] ✅ Statistics suggestions only for factual content
- [ ] ✅ Advice specificity increased (measured by user feedback)
- [ ] ✅ Platform-content fit improved (measured by engagement)

**Technical Invariants** (Must be maintained):
- [ ] ✅ All existing tests pass
- [ ] ✅ Contract structure unchanged
- [ ] ✅ Deterministic ordering preserved
- [ ] ✅ Response time ≤ 10% increase
- [ ] ✅ Memory usage ≤ 10% increase

**Rollback Trigger Conditions**:
- Any P0 behavioral issue detected in production
- Response latency increase > 25%
- Error rate increase > 5%
- User satisfaction scores decrease > 15%

**Rollback Plan**:
1. Set feature flag `STRATIFIED_COUNTERFACTUALS_V2=false`
2. Deploy previous version from git tag `v1.5.0-stable`
3. Restore previous behavior within 15 minutes
4. Investigate issues in staging environment
5. Fix and re-test before next deployment attempt

---

**End of Plan**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
