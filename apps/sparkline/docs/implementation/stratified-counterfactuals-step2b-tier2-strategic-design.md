# STRATIFIED COUNTERFACTUALS - STEP 2B: TIER 2 (STRATEGIC) DESIGN

**Generated**: 2026-01-20
**Phase**: Step 2b - Tier 2 Strategic Counterfactuals Design
**Status**: Design Complete - Ready for Implementation
**Scope**: Tier 2 (Strategic) ONLY - Derive from analysis_traits + decision_gates

---

## 1. SCOPE OF STEP 2B

### What Tier 2 Adds Beyond Tier 1

**Single Focused Addition**: `extensions.counterfactuals.stratified.tier_2` array with 2-3 strategic counterfactuals derived from existing signal fields ONLY.

**New Data Sources for Tier 2**:
- ✅ **`analysis_traits`**: Trait scores for content optimization (headline_attention, emotional_hooks, etc.)
- ✅ **`platform_intelligence.decision_gates`**: Platform-specific probability gates and reasons
- ✅ **Trait-Gate Signal Fusion**: Combining signals from both sources for strategic advice

**Tier 2 Characteristics**:
- **Causal**: Addresses specific low-performing traits or near-miss gates
- **Strategic**: Higher-level optimization (not tactical like Tier 1)
- **Signal-Driven**: Derived from quantified analysis, not generic advice
- **Decision-Safe**: Never contradicts canonical decision, adjusts framing appropriately

### What is Explicitly Out of Scope

**Tier 3 Logic**: No counterfactual-to-counterfactual derivation yet
**New Signal Sources**: No external APIs, no additional analysis engines
**Generic Advice**: No "add emojis" or "post at peak hours" without signal support
**Canonical Decision Override**: Never suggests "safe to post" when decision is "do_not_post"
**UI-Layer Logic**: No assumptions about how frontend will display stratified tiers
**Cross-Tier Ranking**: Tier 2 items ranked within Tier 2, but no global ranking across tiers yet

**Unchanged Systems**:
- Legacy `counterfactuals` array remains byte-identical
- Tier 1 selection logic unchanged
- Core analysis engine unchanged
- All existing extension patterns preserved

### Why Tier 2 is Isolated and Safe

**Isolated Data Reading**: Only reads `analysis_traits` and `platform_intelligence.decision_gates` from finalized response
**Zero Side Effects**: No modifications to existing data, pure interpretation of signals
**Decision Respect**: Uses canonical `analysis.decision` to frame advice appropriately
**Deterministic Logic**: Same traits/gates always produce same Tier 2 advice
**Additive Only**: Extension structure grows, existing structure unchanged
**Feature Flag Protection**: When flag off, Tier 2 completely absent, no trace

---

## 2. TIER 2 CONTRACT (ADDITIVE)

### JSON Structure When Enabled

**When `STRATIFIED_COUNTERFACTUALS=true`**:
```json
{
  "extensions": {
    "counterfactuals": {
      "version": "v1",
      "enabled": true,
      "status": "tier_1_2_active",
      "message": "Stratified counterfactuals - Tier 1 (Fundamentals) + Tier 2 (Strategic) active",
      "stratified": {
        "tier_1": [
          /* Existing Tier 1 items - UNCHANGED */
        ],
        "tier_2": [
          {
            "type": "trait_optimization",
            "content": "Strengthen emotional connection - current emotional_hooks score (0.42) suggests adding personal story or relatable experience",
            "signal_source": "analysis_traits",
            "signal_key": "emotional_hooks",
            "signal_value": 0.42,
            "threshold_crossed": "low",
            "improvement_potential": 0.25,
            "tier": "strategic",
            "category": "content_optimization"
          },
          {
            "type": "platform_gate_optimization",
            "content": "Optimize for X platform engagement - current probability (0.68) just below threshold, consider trending hashtags or timely references",
            "signal_source": "platform_intelligence.decision_gates.x",
            "signal_key": "probability",
            "signal_value": 0.68,
            "threshold_crossed": "near_miss",
            "gate_threshold": 0.70,
            "tier": "strategic",
            "category": "platform_optimization"
          }
        ],
        "all": [
          /* Tier 1 items */,
          /* Tier 2 items */
        ]
      }
    }
  }
}
```

### Tier 2 Item Schema

**Required Fields** (every Tier 2 item MUST have):
```elixir
%{
  "type" => string,                    # "trait_optimization" | "platform_gate_optimization" | "signal_fusion"
  "content" => string,                 # Human-readable strategic advice with signal context
  "signal_source" => string,           # "analysis_traits" | "platform_intelligence.decision_gates.{platform}"
  "signal_key" => string,              # Specific trait name or gate property
  "signal_value" => float,             # Current signal value (0.0-1.0)
  "threshold_crossed" => string,       # "low" | "medium" | "near_miss" | "conflicted"
  "tier" => "strategic",               # Always "strategic" for Tier 2
  "category" => string                 # "content_optimization" | "platform_optimization" | "signal_fusion"
}
```

**Optional Debug Metadata**:
```elixir
%{
  "improvement_potential" => float,    # Expected improvement if advice followed (0.0-1.0)
  "gate_threshold" => float,          # For platform gates: the threshold that was near-missed
  "related_traits" => [string],       # For signal fusion: list of contributing trait names
  "decision_context" => string        # How advice is framed for current canonical decision
}
```

### Field Semantics

| Field | Type | Description | Derivation |
|-------|------|-------------|------------|
| `type` | string | Counterfactual type (trait_optimization, platform_gate_optimization, signal_fusion) | Based on signal source and analysis logic |
| `content` | string | Human-readable strategic advice with signal context | Generated from signal analysis + decision framing |
| `signal_source` | string | Source of the signal triggering this counterfactual | Direct path to signal in response JSON |
| `signal_key` | string | Specific signal identifier (trait name or gate property) | Key within signal source |
| `signal_value` | float | Current signal value | Direct copy from signal source |
| `threshold_crossed` | string | Type of threshold condition met | Computed from signal analysis rules |
| `tier` | string | Always "strategic" for Tier 2 | Hardcoded for Step 2b |
| `category` | string | Strategic advice category | Derived from signal type and optimization target |

### Category Definitions

| Category | Description | Signal Sources |
|----------|-------------|----------------|
| `content_optimization` | Advice for improving content quality based on trait analysis | `analysis_traits` |
| `platform_optimization` | Advice for platform-specific optimization based on gate analysis | `platform_intelligence.decision_gates` |
| `signal_fusion` | Advice combining multiple signals for strategic recommendations | Both trait and gate signals |

---

## 3. TRAIT-DRIVEN COUNTERFACTUAL LOGIC

### Trait Selection Rules

**Low Trait Threshold**: `trait_value < 0.5` (below median performance)
**Medium Trait Threshold**: `0.5 <= trait_value < 0.7` (room for improvement)
**High Trait Threshold**: `trait_value >= 0.7` (sufficient performance, skip)

**Eligible Traits** (only actionable traits with clear improvement paths):
- `headline_attention`: 0.0-1.0 (headline quality and hook strength)
- `emotional_hooks`: 0.0-1.0 (emotional engagement and connection)
- `urgency_signals`: 0.0-1.0 (time-sensitive or urgent framing)
- `curiosity_gaps`: 0.0-1.0 (information gaps that drive engagement)
- `social_proof`: 0.0-1.0 (credibility and social validation signals)

**Ineligible Traits** (no clear counterfactual path):
- Technical metadata traits
- Computed composite scores
- Binary flags or categorical values

### Trait Counterfactual Generation Logic

**Step 1: Filter Low/Medium Traits**
```elixir
eligible_traits = analysis_traits
  |> Enum.filter(fn {_key, value} -> is_number(value) and value < 0.7 end)
  |> Enum.filter(fn {key, _value} -> key in @actionable_trait_keys end)
```

**Step 2: Prioritize by Improvement Potential**
```elixir
# Lower scores = higher improvement potential
prioritized_traits = eligible_traits
  |> Enum.sort_by(fn {_key, value} -> value end)
  |> Enum.take(3)  # Max 3 trait-based counterfactuals
```

**Step 3: Generate Contextual Advice**
```elixir
def generate_trait_counterfactual(trait_key, trait_value, canonical_decision) do
  base_advice = trait_to_advice_mapping(trait_key, trait_value)
  framed_advice = frame_for_decision(base_advice, canonical_decision)

  %{
    "type" => "trait_optimization",
    "content" => framed_advice,
    "signal_source" => "analysis_traits",
    "signal_key" => trait_key,
    "signal_value" => trait_value,
    "threshold_crossed" => threshold_category(trait_value),
    "improvement_potential" => calculate_improvement_potential(trait_value),
    "tier" => "strategic",
    "category" => "content_optimization"
  }
end
```

### Trait → Counterfactual Mapping (Logic)

| Trait | Low Score (< 0.5) | Medium Score (0.5-0.7) |
|-------|-------------------|-------------------------|
| `headline_attention` | "Strengthen headline hook - current score ({score}) suggests lead with compelling question, surprising stat, or bold statement" | "Enhance headline appeal - score ({score}) indicates good foundation, consider adding urgency or curiosity element" |
| `emotional_hooks` | "Add emotional connection - score ({score}) suggests incorporating personal story, shared experience, or emotional trigger" | "Deepen emotional engagement - score ({score}) shows potential, consider stronger emotional language or relatable examples" |
| `urgency_signals` | "Create time sensitivity - score ({score}) indicates lacking urgency, consider deadline, trending topic, or timely reference" | "Amplify urgency - score ({score}) suggests adding stronger time-based motivation or scarcity element" |
| `curiosity_gaps` | "Build curiosity - score ({score}) suggests adding mystery, incomplete information, or 'surprising result' teasing" | "Strengthen curiosity hook - score ({score}) indicates foundation present, enhance with specific unanswered questions" |
| `social_proof` | "Add credibility signals - score ({score}) suggests including testimonials, statistics, or authority references" | "Enhance social validation - score ({score}) shows basic credibility, consider stronger social proof or expert endorsement" |

### Guardrails Preventing Generic Advice

**Signal Context Requirement**: Every trait counterfactual MUST include:
- Current trait score in content
- Specific improvement direction based on score range
- Decision-appropriate framing (not generic "do this")

**Specificity Requirements**:
- ❌ Generic: "Add emojis to your content"
- ✅ Specific: "Strengthen emotional connection - current emotional_hooks score (0.42) suggests adding personal story or relatable experience"

**Causality Requirements**:
- Every counterfactual must explain WHY (the signal) and WHAT (the specific improvement)
- No advice without quantified signal justification
- No advice that could apply to any content regardless of traits

---

## 4. PLATFORM-GATE-DRIVEN COUNTERFACTUAL LOGIC

### Definition of "Near-Miss"

**Near-Miss Gate Threshold**: Gate probability within 0.05 of passing threshold

**Near-Miss Detection Logic**:
```elixir
def near_miss_gate?(gate_data) do
  probability = gate_data["probability"]
  passed = gate_data["passed"]

  # Near miss: failed gate with probability >= 0.65 (assuming 0.7 threshold)
  # OR passed gate with probability <= 0.75 (room for improvement)
  case passed do
    false -> probability >= 0.65 and probability < 0.7
    true -> probability >= 0.7 and probability <= 0.75
  end
end
```

### Gate Eligibility Rules

**Eligible Gates** (platforms with actionable optimization advice):
- `x` (Twitter/X): hashtags, timing, engagement patterns
- `linkedin`: professional framing, industry relevance, network effects
- `instagram`: visual elements, hashtag strategy, story formats
- `tiktok`: trending elements, hook timing, viral patterns
- `facebook`: community engagement, sharing triggers, discussion starters

**Gate Analysis Requirements**:
- Gate must have `probability` score (0.0-1.0)
- Gate must have `passed` boolean
- Gate must have `reasons` array (for contextual advice)

### Platform Gate Counterfactual Generation Logic

**Step 1: Identify Near-Miss Gates**
```elixir
near_miss_gates = platform_intelligence["decision_gates"]
  |> Enum.filter(fn {_platform, gate_data} -> near_miss_gate?(gate_data) end)
  |> Enum.sort_by(fn {_platform, gate_data} -> -gate_data["probability"] end)
  |> Enum.take(2)  # Max 2 platform-based counterfactuals
```

**Step 2: Generate Platform-Specific Advice**
```elixir
def generate_gate_counterfactual(platform, gate_data, canonical_decision) do
  base_advice = platform_to_advice_mapping(platform, gate_data)
  framed_advice = frame_for_decision(base_advice, canonical_decision)

  %{
    "type" => "platform_gate_optimization",
    "content" => framed_advice,
    "signal_source" => "platform_intelligence.decision_gates.#{platform}",
    "signal_key" => "probability",
    "signal_value" => gate_data["probability"],
    "threshold_crossed" => "near_miss",
    "gate_threshold" => 0.70,  # Platform threshold
    "tier" => "strategic",
    "category" => "platform_optimization"
  }
end
```

### Platform → Counterfactual Mapping (Logic)

| Platform | Near-Miss Failed (0.65-0.69) | Near-Miss Passed (0.70-0.75) |
|----------|------------------------------|------------------------------|
| `x` | "Optimize for X engagement - probability ({score}) just below threshold, consider trending hashtags or timely references from recent news" | "Enhance X performance - probability ({score}) crosses threshold but has improvement room, consider viral hooks or engagement-driving questions" |
| `linkedin` | "Professional network optimization - probability ({score}) suggests adding industry insights, professional credentials, or career-relevant framing" | "LinkedIn engagement boost - probability ({score}) is solid foundation, consider thought leadership angle or professional community discussion starters" |
| `instagram` | "Visual-first optimization - probability ({score}) indicates need for stronger visual elements, story format consideration, or hashtag strategy" | "Instagram appeal enhancement - probability ({score}) shows good foundation, consider aesthetic improvements or trend alignment" |
| `tiktok` | "TikTok viral potential - probability ({score}) suggests adding trending audio, hook optimization, or current challenge alignment" | "TikTok engagement boost - probability ({score}) crosses threshold, consider stronger hook timing or viral element amplification" |
| `facebook` | "Facebook community engagement - probability ({score}) suggests adding discussion triggers, sharing incentives, or community-relevant framing" | "Facebook reach optimization - probability ({score}) is promising, consider stronger call-to-action or community discussion elements" |

### Forbidden Advice Patterns

**Generic Platform Advice** (not allowed):
- ❌ "Post at peak hours on X"
- ❌ "Use hashtags on Instagram"
- ❌ "Add visual elements"

**Required Specific Platform Advice** (signal-driven):
- ✅ "Optimize for X engagement - probability (0.68) just below threshold, consider trending hashtags or timely references from recent news cycle"
- ✅ "Instagram visual optimization - probability (0.66) suggests current content lacks visual appeal, consider story format or aesthetic enhancement based on engagement patterns"

**Decision Safety Requirements**:
- Never suggest "post anyway" for `do_not_post` decisions
- Never suggest "platform switch" as primary advice
- Always frame as "if proceeding" or "for improvement" based on canonical decision

---

## 5. PRIORITY & CONFLICT RESOLUTION

### Tier 2 Size Cap

**Maximum Tier 2 Items**: 3 total
**Source Distribution**:
- Max 2 from trait analysis
- Max 2 from platform gate analysis
- Max 1 from signal fusion (if traits + gates both contribute)

**Selection Priority** (when more than 3 candidates):
1. **Lowest trait scores first** (highest improvement potential)
2. **Closest near-miss gates first** (highest optimization probability)
3. **Signal fusion last** (if both trait and gate available)

### Trait vs Gate Conflict Resolution

**Conflict Definition**: Same optimization target from different signal sources

**Example Conflict**:
- Trait: `emotional_hooks` (0.45) → "Add emotional connection"
- Gate: `x.probability` (0.68) → "Add engagement hooks for X"
- Both suggest content engagement optimization

**Resolution Logic**:
```elixir
def resolve_trait_gate_conflict(trait_item, gate_item) do
  # Combine signals into signal fusion item
  %{
    "type" => "signal_fusion",
    "content" => "Multi-signal optimization - emotional engagement (trait: #{trait_item.signal_value}) and X platform optimization (gate: #{gate_item.signal_value}) both suggest strengthening emotional hooks with platform-specific elements",
    "signal_source" => "trait_and_gate_fusion",
    "related_traits" => [trait_item.signal_key],
    "related_gates" => [gate_item.signal_source],
    "threshold_crossed" => "conflicted",
    "tier" => "strategic",
    "category" => "signal_fusion"
  }
end
```

### Multiple Traits Firing

**When 3+ traits below threshold**:
1. Sort by trait score (lowest first)
2. Take top 2 traits
3. If scores are within 0.1, prioritize by improvement potential calculation

**Improvement Potential Calculation**:
```elixir
def calculate_improvement_potential(trait_value) do
  # Lower current value = higher ceiling for improvement
  case trait_value do
    v when v < 0.3 -> 0.4  # High potential
    v when v < 0.5 -> 0.25 # Medium potential
    v when v < 0.7 -> 0.15 # Low potential
    _ -> 0.0               # No potential
  end
end
```

### Interaction with Tier 1 (No Duplication)

**Duplication Prevention**:
- Check Tier 1 categories before adding Tier 2
- If Tier 1 has "headline" type, Tier 2 `headline_attention` trait generates different framing
- If Tier 1 has "timing" type, Tier 2 platform optimization avoids timing-specific advice

**Complementary Positioning**:
- Tier 1: Tactical ("Try stronger hook")
- Tier 2: Strategic ("Strengthen emotional connection - current emotional_hooks score (0.42) suggests adding personal story")
- Different levels of advice, not conflicting advice

---

## 6. CANONICAL DECISION SAFETY

### Respecting `analysis.decision`

**Decision Reading**: Extract `canonical_decision = response["analysis"]["decision"]`

**Decision Framing Rules**:

| Decision | Tier 2 Framing |
|----------|----------------|
| `do_not_post` | "If revising content for future use, consider..." |
| `revise_content` | "To improve content before posting, consider..." |
| `post` | "To optimize current content performance, consider..." |

### Decision-Specific Language Adjustments

**For `do_not_post` Decision**:
- ❌ Forbidden: "Post with these changes"
- ❌ Forbidden: "This will improve posting success"
- ✅ Required: "If creating future content on this topic, consider..."
- ✅ Required: "For content improvement in revision, consider..."

**For `revise_content` Decision**:
- ❌ Forbidden: "Content is ready to post"
- ❌ Forbidden: "These changes guarantee success"
- ✅ Required: "To strengthen content before posting, consider..."
- ✅ Required: "Content revision opportunity: ..."

**For `post` Decision**:
- ❌ Forbidden: "Content needs major changes before posting"
- ❌ Forbidden: "Do not post without these changes"
- ✅ Required: "To optimize performance of approved content, consider..."
- ✅ Required: "Additional optimization opportunity: ..."

### Preventing "Safe to Post" Leakage

**Forbidden Patterns**:
- Never suggest that following Tier 2 advice makes `do_not_post` content safe to post
- Never imply that Tier 2 changes override canonical decision
- Never use language like "now ready for posting" or "posting approved"

**Required Patterns**:
- Always acknowledge canonical decision as authoritative
- Frame Tier 2 as supplementary optimization, not decision revision
- Use conditional language appropriate to decision context

**Implementation**:
```elixir
def frame_for_decision(base_advice, canonical_decision) do
  prefix = case canonical_decision do
    "do_not_post" -> "If revising content for future use, "
    "revise_content" -> "To improve content before posting, "
    "post" -> "To optimize current content performance, "
    _ -> ""
  end

  prefix <> base_advice
end
```

---

## 7. REGRESSION & INTEGRITY PROTECTION

### Legacy Fields Unchanged

**Critical Guarantees**:
- `counterfactuals` array remains byte-identical
- `analysis_traits` object remains byte-identical
- `platform_intelligence.decision_gates` remains byte-identical
- All other existing fields remain unchanged

**Test Validation Strategy**:
```elixir
# Test: Legacy fields preservation with Tier 2 active
def test_tier_2_preserves_legacy_fields do
  # Generate response with Tier 2 enabled
  response_with_tier2 = generate_response_with_tier2()

  # Generate baseline response (Tier 2 disabled)
  response_baseline = generate_response_without_tier2()

  # Assert all legacy fields byte-identical
  assert response_with_tier2["counterfactuals"] == response_baseline["counterfactuals"]
  assert response_with_tier2["analysis_traits"] == response_baseline["analysis_traits"]
  assert response_with_tier2["platform_intelligence"] == response_baseline["platform_intelligence"]
  assert response_with_tier2["analysis"] == response_baseline["analysis"]
end
```

### Tier 1 Unchanged

**Tier 1 Isolation Guarantee**:
- Tier 1 selection logic unchanged
- Tier 1 array contents unchanged
- Tier 1 ordering unchanged
- Tier 1 metadata unchanged

**Test Validation**:
```elixir
# Test: Tier 1 remains identical when Tier 2 added
def test_tier_1_unchanged_with_tier_2 do
  # Same analysis input for both tests
  analysis = create_test_analysis()

  # Generate with only Tier 1
  tier_1_only = generate_with_tier_1_only(analysis)

  # Generate with Tier 1 + Tier 2
  tier_1_and_2 = generate_with_tier_1_and_2(analysis)

  # Assert Tier 1 arrays are byte-identical
  assert get_in(tier_1_only, ["extensions", "counterfactuals", "stratified", "tier_1"]) ==
         get_in(tier_1_and_2, ["extensions", "counterfactuals", "stratified", "tier_1"])
end
```

### Tier 2 Omitted When Flag Off

**Feature Flag Behavior**:
- When `STRATIFIED_COUNTERFACTUALS != "true"`, no `extensions.counterfactuals` key
- When `STRATIFIED_COUNTERFACTUALS == "true"`, Tier 2 array present
- Instant toggle capability maintained

### Deterministic Output

**Same Input → Same Output Guarantee**:
- Same `analysis_traits` always produces same Tier 2 trait items
- Same `decision_gates` always produces same Tier 2 gate items
- Same combination always produces same Tier 2 ordering
- No randomness, no timestamps, no external state

**Test Requirements**:
```elixir
# Test: Tier 2 determinism validation
def test_tier_2_deterministic do
  analysis = create_analysis_with_traits_and_gates()

  # Generate Tier 2 twice
  response_1 = generate_response(analysis)
  response_2 = generate_response(analysis)

  # Extract tier_2 arrays
  tier_2_first = get_in(response_1, ["extensions", "counterfactuals", "stratified", "tier_2"])
  tier_2_second = get_in(response_2, ["extensions", "counterfactuals", "stratified", "tier_2"])

  # Assert byte-identical
  assert tier_2_first == tier_2_second
end
```

---

## 8. VERIFICATION CHECKLIST (STAGING)

### Sample Payload Testing

**Test Case 1: Low Trait Scores**
```json
{
  "analysis_traits": {
    "headline_attention": 0.35,
    "emotional_hooks": 0.42,
    "urgency_signals": 0.15
  },
  "platform_intelligence": {
    "decision_gates": {
      "x": {"probability": 0.68, "passed": false}
    }
  }
}
```
**Expected Tier 2**: 2-3 items (urgency_signals + emotional_hooks traits, x gate near-miss)

**Test Case 2: Near-Miss Gates Only**
```json
{
  "analysis_traits": {
    "headline_attention": 0.85,
    "emotional_hooks": 0.78
  },
  "platform_intelligence": {
    "decision_gates": {
      "linkedin": {"probability": 0.66, "passed": false},
      "instagram": {"probability": 0.73, "passed": true}
    }
  }
}
```
**Expected Tier 2**: 2 items (linkedin near-miss, instagram improvement room)

**Test Case 3: No Signals (High Traits + Passed Gates)**
```json
{
  "analysis_traits": {
    "headline_attention": 0.92,
    "emotional_hooks": 0.85
  },
  "platform_intelligence": {
    "decision_gates": {
      "x": {"probability": 0.89, "passed": true}
    }
  }
}
```
**Expected Tier 2**: Empty array (no optimization signals)

### Tier 2 Presence/Absence Validation

**When Tier 2 SHOULD be present**:
- ✅ At least 1 trait < 0.7
- ✅ OR at least 1 near-miss gate (0.65-0.75 probability)
- ✅ AND `STRATIFIED_COUNTERFACTUALS=true`

**When Tier 2 SHOULD be absent**:
- ❌ All traits >= 0.7 AND no near-miss gates
- ❌ OR `STRATIFIED_COUNTERFACTUALS != "true"`
- ❌ OR missing `analysis_traits` or `platform_intelligence.decision_gates`

### Sanity Checks for Causality

**Content Specificity Check**:
- Every Tier 2 item MUST include actual signal value in content
- Every Tier 2 item MUST explain WHY the advice applies
- No generic advice without quantified justification

**Decision Safety Check**:
- For `do_not_post`: No advice suggesting content is ready to post
- For `revise_content`: Advice framed as "before posting" improvements
- For `post`: Advice framed as "optimization" not "required changes"

**Signal Source Validation**:
- Every `signal_source` MUST point to valid path in response JSON
- Every `signal_value` MUST match value at `signal_source` path
- Every `threshold_crossed` MUST be justified by signal_value

**Duplicatio Prevention Check**:
- No Tier 2 advice that duplicates Tier 1 advice
- No two Tier 2 items with identical optimization target
- Signal fusion used when trait and gate target same improvement

### Staging Deployment Validation Commands

**Test Extension Toggle**:
```bash
# Enable extension
export STRATIFIED_COUNTERFACTUALS=true

# Test with low traits
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT" \
  -d '{"content":"weak headline bad content","platform":"x"}' | jq '.extensions.counterfactuals.stratified.tier_2'

# Should return: array with trait-based optimizations

# Disable extension
export STRATIFIED_COUNTERFACTUALS=false

# Same request
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT" \
  -d '{"content":"weak headline bad content","platform":"x"}' | jq '.extensions.counterfactuals'

# Should return: null (key absent)
```

**Test Decision Framing**:
```bash
# Test with different canonical decisions
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT" \
  -d '{"content":"controversial bad content","platform":"x"}' | jq '.extensions.counterfactuals.stratified.tier_2[].content'

# Verify: advice framed as "If revising content for future use" for do_not_post
```

---

## 9. EXIT CRITERIA FOR STEP 2B

### Evidence Step 2b is Complete

**Functional Evidence**:
- ✅ Tier 2 array present when traits < 0.7 or gates are near-miss
- ✅ Tier 2 array absent when no qualifying signals
- ✅ Every Tier 2 item includes signal value and source in content
- ✅ Decision framing appropriate for canonical decision
- ✅ Feature flag toggle works (enabled → disabled → enabled)

**Regression Evidence**:
- ✅ All Step 1 tests still passing (6/6)
- ✅ All Step 2a tests still passing (8/8)
- ✅ New Step 2b tests passing (6/6 minimum)
- ✅ Legacy fields byte-identical in A/B comparison
- ✅ Tier 1 selection unchanged with Tier 2 active

**Quality Evidence**:
- ✅ No generic advice in Tier 2 items
- ✅ All advice causally linked to specific signals
- ✅ No "safe to post" leakage for `do_not_post` decisions
- ✅ Deterministic output across multiple runs
- ✅ Performance regression < 10ms

### Test Coverage Requirements

**Required Tests for Step 2b** (minimum 6 tests):
1. `test "generates tier_2 from low trait scores"`
2. `test "generates tier_2 from near-miss gates"`
3. `test "combines trait and gate signals via signal fusion"`
4. `test "tier_2 empty when no qualifying signals"`
5. `test "decision framing adjusts for canonical decision"`
6. `test "tier_2 deterministic across multiple requests"`

**Integration Tests**:
- Tier 1 + Tier 2 coexistence test
- Feature flag toggle with both tiers test
- Legacy field preservation with Tier 2 active test

### What Must Be True Before Step 3 (Tier 3)

**Step 2b Prerequisites Completed**:
- ✅ Tier 2 implementation stable in staging for 24+ hours
- ✅ A/B testing shows zero regression on legacy fields
- ✅ Manual validation shows appropriate advice quality
- ✅ Performance benchmarks within acceptable range
- ✅ Decision safety validated across all decision types

**Architecture Foundation**:
- ✅ Signal-driven counterfactual pattern proven effective
- ✅ Multi-tier extension structure scales properly
- ✅ Feature flag control mechanism tested and reliable
- ✅ Test coverage pattern established for additional tiers

**Quality Standards**:
- ✅ No generic advice in production output
- ✅ All counterfactuals causally justified by signals
- ✅ Decision safety enforced without bypass possibility
- ✅ Deterministic behavior mathematically proven

**Tier 3 Readiness Indicators**:
- Tier 1 + Tier 2 working in harmony
- Extension structure ready for `tier_3` array addition
- Signal processing pattern ready for counterfactual-to-counterfactual derivation
- Cross-tier ranking foundation established (in `all` array)

---

**Step 2b complete when Tier 2 produces causal, signal-driven counterfactuals without altering legacy output and with canonical decision safety guaranteed.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
