# Stratified Counterfactuals P1 Smartness Plan - Engine v1.5.2

**Date**: 2026-01-20
**Current Version**: v1.5.1
**Target Version**: v1.5.2
**Classification**: Quality Upgrade (Zero Contract Changes)

---

## A) Executive Summary

### Why the Engine Feels Dumb Today

The Stratified Counterfactuals Engine currently behaves like a **safe template engine**, not a **context-aware editor**:

1. **No Content Anchoring**: Tier 1 advice is generic structural templates, never referencing actual post content
2. **Trigger-Driven Templates**: Tier 2 fires trait-based templates regardless of content relevance or appropriateness
3. **Platform Advice Leakage**: Facebook-style advice appears for LinkedIn posts due to insufficient platform filtering
4. **Abstract Experiment Descriptions**: Tier 3 describes experiments in tooling-speak rather than concrete procedural steps
5. **Blanket Statistics Recommendations**: "Add data points" suggested for story/opinion posts where statistics are inappropriate
6. **Zero Content Pointing**: Engine never references specific parts of the post (hook, opening line, CTA)

### What Will Change After P1

The engine will exhibit **human-editor plausibility** through six targeted smartness improvements:

1. **Content-Anchored Tier 1**: References actual post features (weak hook, missing CTA, structure issues)
2. **Earned Tier 2 Advice**: Trait-based templates only appear when contextually appropriate for content type
3. **Platform-Constrained Advice**: Facebook advice for Facebook, LinkedIn advice for LinkedIn, no cross-contamination
4. **Procedural Tier 3**: Experiments become 2-3 step actionable procedures, not abstract descriptions
5. **Content-Type-Aware Statistics**: Statistics suggested only for factual/claim-heavy content, not stories/opinions
6. **Specific Content Pointing**: Advice references first line, closing, or specific structural elements when detected

### Why This Can Be Implemented Today Without Regression

- **Rendering Layer Only**: All changes occur in final content generation, preserving signal processing and scoring
- **Selection Logic**: Prefer filtering/suppressing inappropriate advice over generating new advice
- **Minimal Heuristics**: Use simple pattern matching (first 2 lines, keyword detection) rather than deep analysis
- **Deterministic Rules**: All heuristics are explicit boolean conditions, maintaining identical outputs for identical inputs
- **Safe Fallbacks**: Every heuristic includes graceful degradation to current behavior

---

## B) Evidence & Code Locations

| Problem | File | Function | Lines | Code Evidence |
|---------|------|----------|-------|---------------|
| **P1.1: Generic Tier 1** | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `generate_concrete_tier1_content` | 1722-1745 | `"Add specific numbers or compelling question to headline"` (generic template) |
| **P1.2: Trigger-Driven Tier 2** | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `select_trait_based_items` + trait mapping | 2040-2046 | `"analytical thinking" -> "Include 2-3 data points or statistics with sources"` (always fires) |
| **P1.3: Platform Advice Leakage** | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | Platform advice generation | 2242-2248 | `case platform do` mapping with generic fallback `_ -> "optimized format and timing"` |
| **P1.4: Abstract Tier 3** | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | Tier 3 experimental generation | 2157-2171 | `"EXPERIMENT: Test #{experiment_type} for #{safe_modality} - A/B testing opportunity"` (tooling-speak) |
| **P1.5: Blanket Statistics** | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | Trait advice mapping | 2042 | `"analytical thinking" -> "Include 2-3 data points or statistics with sources"` (no content type check) |
| **P1.6: No Content Pointing** | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `select_tier_1_items` | 1681-1688 | Basic string cleaning only, no content structure analysis |

---

## C) Fixes — One Section Per Problem

### P1.1: Content-Anchored Tier 1 Advice

**Intent**: Emulate a human editor who reads the post and suggests specific improvements based on what they observe.

**Minimal Rule/Heuristic**:
```
IF first_line.length < 10 OR first_line matches generic_patterns THEN
  suggest hook improvement pointing to first line
ELIF content lacks question marks AND content lacks call_to_action_patterns THEN
  suggest engagement improvement
ELIF content.split("\n").length == 1 AND content.length > 200 THEN
  suggest structure improvement with line breaks
ELSE
  use current template selection
```

**Implementation Location**:
- Function: `generate_concrete_tier1_content/2` in `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` lines 1722-1745
- Add content analysis parameter and conditional logic before template selection

**Behavior Examples**:
- **Before**: "Add specific numbers or compelling question to headline"
- **After**: "Strengthen your opening line with a specific question or surprising fact"

**Failure Modes**:
- **When NOT to apply**: Content < 20 words (too short for analysis)
- **Graceful degradation**: Fall back to current generic template if heuristics fail to match

**Determinism Guarantee**:
- Same content structure → same heuristic match → identical advice
- Heuristics are boolean pattern matches (deterministic)
- Ordering unchanged: same ui_priority, tier, and confidence scoring

### P1.2: Earned Trait-Based Advice (Content-Type Gating)

**Intent**: Emulate a human editor who considers whether trait-based advice matches the content type.

**Minimal Rule/Heuristic**:
```
content_type = detect_minimal_content_type(content)

IF trait_name == "analytical_thinking" AND content_type NOT IN ["factual", "claim_based"] THEN
  suppress this trait advice
ELIF trait_name == "creativity" AND content_type == "data_heavy" THEN
  suppress this trait advice
ELSE
  proceed with current trait advice
```

**Implementation Location**:
- Function: `select_trait_based_items/2` in `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` lines 1813-1853
- Add content-type check before trait advice inclusion

**Behavior Examples**:
- **Before**: "Include 2-3 data points or statistics with sources" (appears for personal stories)
- **After**: Statistics advice only appears for posts containing claims or factual assertions

**Failure Modes**:
- **When NOT to apply**: Content-type detection fails (< 30 words)
- **Graceful degradation**: Include trait advice if unsure (current behavior)

**Determinism Guarantee**:
- Content type detection based on explicit patterns (numbers, claim words)
- Same content → same detected type → same suppression decisions
- Filtering maintains deterministic ordering of remaining items

### P1.3: Platform-Constrained Advice

**Intent**: Emulate a human editor who knows platform-specific best practices and doesn't mix them.

**Minimal Rule/Heuristic**:
```
platform_advice_map = %{
  "facebook" => facebook_specific_templates,
  "linkedin" => linkedin_specific_templates,
  "x" => x_specific_templates,
  "instagram" => instagram_specific_templates
}

advice = platform_advice_map[platform] || generic_cross_platform_advice
ASSERT: advice does not contain platform-specific terms for wrong platform
```

**Implementation Location**:
- Function: Platform advice generation in `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` lines 2242-2248
- Replace generic fallback with platform-constrained mapping

**Behavior Examples**:
- **Before**: "EXPERIMENT: facebook shorter posts" appears for LinkedIn content
- **After**: LinkedIn content gets "EXPERIMENT: thought leadership series", Facebook content gets "EXPERIMENT: discussion starters"

**Failure Modes**:
- **When NOT to apply**: Unknown platform
- **Graceful degradation**: Use cross-platform generic advice

**Determinism Guarantee**:
- Platform parameter is fixed input → deterministic advice selection
- No cross-platform contamination through explicit mapping
- Same platform → same advice category

### P1.4: Procedural Tier 3 Experiments

**Intent**: Emulate a human editor who gives actionable next steps, not abstract experiment descriptions.

**Minimal Rule/Heuristic**:
```
FORMAT: "EXPERIMENT: [Goal] - Step 1: [Action]. Step 2: [Action]. Step 3: [Measure]."

REQUIREMENTS:
- Each step must be verb-based and actionable
- Final step must include measurement/observation
- Steps must take < 15 minutes total
- No numeric performance promises
```

**Implementation Location**:
- Function: Tier 3 experimental generation in `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` lines 2157-2171
- Replace abstract descriptions with 3-step procedure templates

**Behavior Examples**:
- **Before**: "EXPERIMENT: Test content_modality for visual_content - A/B testing opportunity"
- **After**: "EXPERIMENT: Image engagement test - Step 1: Post with image. Step 2: Post text-only version 2 hours later. Step 3: Compare engagement after 24 hours."

**Failure Modes**:
- **When NOT to apply**: Experiment type is too complex for simple steps
- **Graceful degradation**: Use simplified 2-step format

**Determinism Guarantee**:
- Same experiment type → same step template → identical procedure
- Step templates are pre-defined and deterministic
- No generative variation

### P1.5: Content-Type-Aware Statistics Suggestions

**Intent**: Emulate a human editor who suggests statistics for factual claims, not personal stories.

**Minimal Rule/Heuristic**:
```
content_type = detect_content_type(content)

IF trait_name == "analytical_thinking" THEN
  IF content_type IN ["factual", "claim_based", "business_analysis"] THEN
    "Include 2-3 data points or statistics with sources"
  ELSE
    "Add specific examples or concrete case studies"
  END
END
```

**Implementation Location**:
- Function: Trait advice mapping in `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` line 2042
- Add conditional logic around statistics recommendation

**Behavior Examples**:
- **Before**: "Include 2-3 data points" (appears for "My journey as an entrepreneur" story)
- **After**: "Add specific examples or concrete case studies" (appropriate for stories)

**Failure Modes**:
- **When NOT to apply**: Content type ambiguous (mixed factual/personal)
- **Graceful degradation**: Use example-based advice when unsure

**Determinism Guarantee**:
- Content type detection based on explicit keyword/pattern matching
- Same content patterns → same type classification → same advice variant
- No probabilistic classification

### P1.6: Specific Content Pointing

**Intent**: Emulate a human editor who points to specific parts of the post that need improvement.

**Minimal Rule/Heuristic**:
```
first_two_lines = content.split("\n")[0..1].join(" ").trim()
IF first_two_lines.length < 20 OR matches_generic_patterns(first_two_lines) THEN
  "Strengthen your opening: '#{truncate(first_two_lines, 50)}...' with a specific question or fact"
ELIF content lacks_call_to_action() AND content.length > 100 THEN
  "Add a clear call-to-action at the end to drive engagement"
ELSE
  current_generic_advice
END
```

**Implementation Location**:
- Function: `generate_concrete_tier1_content/2` in `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` lines 1722-1745
- Add content reference parameter and pointing logic

**Behavior Examples**:
- **Before**: "Add compelling question to headline"
- **After**: "Strengthen your opening: 'Here are some thoughts on AI...' with a specific question or surprising statistic"

**Failure Modes**:
- **When NOT to apply**: Content too short (< 30 words) for meaningful pointing
- **Graceful degradation**: Use generic structural advice

**Determinism Guarantee**:
- Same opening lines → same truncation → same pointing advice
- Pattern matching is deterministic boolean logic
- Content reference preserves identical outputs for identical inputs

---

## D) Micro-Heuristics Implementation

### Content Type Detection (Minimal)

**Allowed Implementation**:
```elixir
defp detect_minimal_content_type(content) do
  cond do
    String.contains?(content, ["data shows", "study found", "research indicates", "%", "according to"]) ->
      "factual"
    String.contains?(content, ["I think", "my opinion", "personally", "I believe", "in my experience"]) ->
      "opinion"
    String.contains?(content, ["my journey", "I learned", "when I", "story"]) ->
      "story"
    true ->
      "mixed"
  end
end
```

### Hook Detection (Minimal)

**Allowed Implementation**:
```elixir
defp analyze_opening(content) do
  first_two_lines = content |> String.split("\n") |> Enum.take(2) |> Enum.join(" ")

  %{
    is_weak: String.length(first_two_lines) < 15 or matches_generic_patterns(first_two_lines),
    content: String.slice(first_two_lines, 0, 50),
    needs_improvement: String.contains?(first_two_lines, ["here are", "some thoughts", "I wanted to share"])
  }
end
```

**Forbidden Approaches**:
- Entity extraction pipelines
- Semantic role labeling
- LLM calls for content understanding
- Probabilistic machine learning classifiers

---

## E) Test Plan

### P1.1: Tier 1 Anchoring Tests

```elixir
test "tier 1 advice references actual content when weak opening detected" do
  content = "Here are some thoughts on AI. It will change everything. We need to prepare."
  result = analyze_content(%{content: content, platform: "linkedin"})
  tier_1_advice = get_tier_1_advice(result)

  # ASSERT: No generic advice
  refute String.contains?(tier_1_advice, "Add specific numbers or compelling question")

  # ASSERT: Points to actual content
  assert String.contains?(tier_1_advice, "Here are some thoughts")
  assert String.contains?(tier_1_advice, "opening")
end

test "determinism: same weak opening produces identical advice" do
  content = "Some thoughts on business. Very important topic."
  result_1 = analyze_content(%{content: content, platform: "linkedin"})
  result_2 = analyze_content(%{content: content, platform: "linkedin"})

  assert get_tier_1_advice(result_1) == get_tier_1_advice(result_2)
end
```

### P1.2: Earned Trait Advice Tests

```elixir
test "statistics advice suppressed for story content" do
  story_content = "My journey as an entrepreneur taught me valuable lessons. When I started, I believed..."
  result = analyze_content(%{content: story_content, platform: "linkedin"})

  # ASSERT: No statistics recommendation
  refute any_advice_contains?(result, "Include 2-3 data points")
  refute any_advice_contains?(result, "statistics with sources")
end

test "statistics advice appears for factual content" do
  factual_content = "Data shows that 73% of companies are adopting AI. According to recent studies..."
  result = analyze_content(%{content: factual_content, platform: "linkedin"})

  # ASSERT: Statistics recommendation appears (if analytical thinking trait triggers)
  if has_analytical_thinking_trait?(result) do
    assert any_advice_contains?(result, "data points")
  end
end
```

### P1.3: Platform Constraint Tests

```elixir
test "facebook advice only for facebook platform" do
  content = "What's your biggest challenge with remote work?"
  facebook_result = analyze_content(%{content: content, platform: "facebook"})
  linkedin_result = analyze_content(%{content: content, platform: "linkedin"})

  facebook_advice = extract_all_advice(facebook_result)
  linkedin_advice = extract_all_advice(linkedin_result)

  # ASSERT: No Facebook-specific advice in LinkedIn result
  refute any_advice_contains?(linkedin_advice, "tag 2-3 relevant groups")
  refute any_advice_contains?(linkedin_advice, "discussion question")
end
```

### P1.4: Procedural Tier 3 Tests

```elixir
test "tier 3 experiments are procedural, not abstract" do
  result = analyze_content(%{content: "AI will transform business", platform: "linkedin"})
  tier_3_items = get_tier_3_items(result)

  for item <- tier_3_items do
    content = item["content"]

    # ASSERT: Contains step format
    assert String.contains?(content, "Step 1:")
    assert String.contains?(content, "Step 2:") or String.contains?(content, "Step 3:")

    # ASSERT: Not abstract tooling-speak
    refute String.contains?(content, "A/B testing opportunity")
    refute String.contains?(content, "modality variation")
  end
end
```

### P1.5: Content-Type Statistics Tests

```elixir
test "story content gets examples, not statistics" do
  story = "I learned a hard lesson when my startup failed. Here's what happened..."
  result = analyze_content(%{content: story, platform: "linkedin"})

  # ASSERT: Example-based advice, not statistics
  assert any_advice_contains?(result, "specific examples") or any_advice_contains?(result, "case studies")
  refute any_advice_contains?(result, "data points")
  refute any_advice_contains?(result, "statistics")
end
```

### Determinism Regression Tests

```elixir
test "identical input produces identical stratified output after P1" do
  content = "AI will transform business across all industries"

  result_1 = analyze_content(%{content: content, platform: "linkedin"})
  result_2 = analyze_content(%{content: content, platform: "linkedin"})
  result_3 = analyze_content(%{content: content, platform: "linkedin"})

  stratified_1 = result_1.extensions.counterfactuals.stratified
  stratified_2 = result_2.extensions.counterfactuals.stratified
  stratified_3 = result_3.extensions.counterfactuals.stratified

  assert stratified_1 == stratified_2
  assert stratified_2 == stratified_3
end

test "micro-edit produces bounded changes" do
  original = "AI will transform business"
  micro_edit = "AI will transform businesses"

  result_1 = analyze_content(%{content: original, platform: "linkedin"})
  result_2 = analyze_content(%{content: micro_edit, platform: "linkedin"})

  # ASSERT: Structure similarity (same number of tiers, similar advice categories)
  assert same_tier_structure?(result_1, result_2)

  # ASSERT: Bounded change (not completely different advice)
  change_magnitude = calculate_advice_difference(result_1, result_2)
  assert change_magnitude < 0.3  # Less than 30% different
end
```

### Regression Prevention Tests

**What to Assert**:
- Advice is more specific and contextual than before
- No psychometric language in content strings
- Platform advice matches platform
- Tier 3 contains actionable steps

**What NOT to Assert**:
- Exact advice wording (may change as heuristics improve)
- Advice ordering within tiers (may shift based on relevance)
- Presence of specific advice items (may be filtered out appropriately)

**Prevented Regressions**:
- Generic advice becoming even more generic
- Platform advice cross-contamination increasing
- Statistics recommended for inappropriate content types
- Tier 3 becoming more abstract instead of procedural

---

## F) Versioning & Rollback

### Version Declaration: v1.5.2

**Version Field Update**:
- Location: `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` line 1621
- Change: `"version" => "v1.5.2"`
- Comment: "P1 Quality upgrades: content-anchored advice, earned suggestions, procedural experiments"

### Rollback Process

**Primary Method: Git Revert**
```bash
# Identify P1 implementation commit
git log --oneline --grep="v1.5.2"

# Revert changes
git revert <commit-hash>

# Verify rollback
mix compile
fly deploy --app sparkline-staging --remote-only
```

**Rollback Verification**:
1. Version field shows "v1.5.1"
2. Generic advice reappears ("Apply specific content optimization techniques")
3. Statistics advice appears for story content again
4. Tier 3 experiments return to abstract descriptions
5. Platform advice becomes generic again

### Independent P1 Fix Rollback

**Granular Rollback Strategy**:
- Each P1 fix can be independently reverted by targeting specific function changes
- Content type detection can be disabled with feature flag if needed
- Platform constraints can be loosened without affecting other fixes
- Procedural Tier 3 can revert to abstract while keeping other improvements

**NOT Recommended**: Partial rollbacks increase complexity. Full revert is preferred.

---

## G) Acceptance Criteria

### Concrete "Done" Conditions

#### P1.1: Content Anchoring
- ✅ **Tier 1 references actual content in ≥ 60% of cases** (when weak openings or structure issues detected)
- ✅ **Zero occurrences of generic advice when content-specific issues are detected**
- ✅ **Opening line references appear in advice when hook is weak**

#### P1.2: Earned Suggestions
- ✅ **"Add statistics" never appears for story/opinion content types**
- ✅ **Trait-based advice appears only when contextually appropriate for detected content type**
- ✅ **Content type detection accuracy ≥ 80% for clear story vs factual distinction**

#### P1.3: Platform Constraints
- ✅ **Zero Facebook-specific advice in LinkedIn results**
- ✅ **Zero LinkedIn-specific advice in Facebook results**
- ✅ **Platform advice vocabulary matches platform (no cross-contamination)**

#### P1.4: Procedural Experiments
- ✅ **100% of Tier 3 experiments contain "Step 1:" and "Step 2:" format**
- ✅ **Zero occurrences of "A/B testing opportunity" or similar tooling-speak**
- ✅ **Final step always includes measurement/observation instruction**

#### P1.5: Content-Type Statistics
- ✅ **Statistics suggestions appear only for factual/claim-based content**
- ✅ **Story content receives example-based advice instead of statistics**
- ✅ **Opinion content receives perspective/experience-based advice**

#### P1.6: Content Pointing
- ✅ **Tier 1 advice references specific text from post in ≥ 40% of cases**
- ✅ **Opening line improvements quote actual opening text**
- ✅ **CTA suggestions appear when posts lack clear calls-to-action**

### Technical Acceptance

#### Contract Compliance
- ✅ **JSON schema validation passes** (same structure as v1.5.1)
- ✅ **No new fields added** to counterfactuals contract
- ✅ **Extensions.counterfactuals.stratified.{all, tier_1, tier_2, tier_3} unchanged**

#### Determinism Guarantee
- ✅ **Same input produces byte-identical output** across 3 consecutive runs
- ✅ **Micro-edits produce bounded changes** (< 30% advice variation)
- ✅ **Ordering rules unchanged** (ui_priority → tier → impact → confidence → content)

#### Performance Maintenance
- ✅ **Response time increase ≤ 10%** from v1.5.1 baseline
- ✅ **Zero new dependencies** or external API calls
- ✅ **Memory usage increase ≤ 5%**

#### Quality Gates
- ✅ **Zero compilation warnings**
- ✅ **All existing tests pass** without modification
- ✅ **Zero psychometric language** in any user-facing content strings

### Rollback Acceptance
- ✅ **Rollback tested** successfully on staging environment
- ✅ **Rollback verification checklist** confirms return to v1.5.1 behavior
- ✅ **Rollback time** ≤ 10 minutes (git revert + deploy)

---

**Plan Status**: Ready for P1 Implementation
**Risk Level**: LOW (rendering layer improvements, deterministic heuristics)
**Implementation Complexity**: MODERATE (6 targeted improvements with minimal heuristics)
**Rollback Confidence**: HIGH (git revert, no infrastructure changes)
**Production Readiness**: HIGH (after P1 validation passes acceptance criteria)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
