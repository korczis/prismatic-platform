# Engine 1.6 Stratified Counterfactuals Implementation Plan

**Date**: 2026-01-20
**Current Version**: v1.5.1
**Target Version**: v1.6.0
**Classification**: Quality Upgrade (Zero Contract Changes)
**Risk Level**: LOW (selection + rendering only)

---

## A) Engine 1.6 Executive Summary

### What Changes from 1.5.x → 1.6.0

Engine 1.6 transforms the Stratified Counterfactuals system from a **cautious template engine** to a **context-aware human editor**:

1. **Content-Anchored Tier 1**: Advice references actual post features instead of generic structural templates
2. **Earned Tier 2 Advice**: Signal-based suggestions appear only when contextually appropriate for content type
3. **Platform-Constrained Advice**: Zero cross-platform contamination through strict platform filtering
4. **Procedural Tier 3 Experiments**: Step-by-step actionable procedures instead of abstract experiment descriptions
5. **Content-Type-Aware Statistics**: Statistics suggested only for factual/claim-based content, not stories
6. **Specific Content Pointing**: Direct references to opening lines, structure, and specific text segments

### Why Users Will Feel the Engine is "Smarter"

**Current Experience (1.5.x)**: "Add strong opening hook" (generic, ignoring that user already has a compelling question)

**New Experience (1.6.0)**: "Strengthen your opening: 'Here are some thoughts...' → Try a specific question or surprising statistic instead"

Users will notice:
- Advice that clearly read their actual content
- Suggestions that fit their content type (story vs. factual)
- Platform advice that matches their chosen platform
- Experiments with concrete next steps they can execute
- Zero irrelevant suggestions (no statistics for personal stories)

### Why This is Safe and Non-Regressive

- **Contract Preservation**: Identical JSON schema, zero new fields or structure changes
- **Rendering Layer Only**: All changes occur in final advice generation, preserving signal processing
- **Deterministic Heuristics**: Simple boolean rules (first-person pronouns, platform matching) ensure identical outputs
- **Conservative Filtering**: Prefer suppressing inappropriate advice over generating new advice
- **Graceful Fallback**: Every heuristic includes safe degradation to current 1.5.x behavior
- **Independent Rollback**: Each fix can be individually reverted via targeted git operations

---

## B) Evidence Map

| Problem | File | Function | Lines | Responsibility | Proof (rg snippet) |
|---------|------|----------|-------|----------------|-------------------|
| **Generic Tier 1** | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `select_tier_1_items/2` | 1679-1705 | Generates hardcoded tier 1 templates | `frame_for_decision("Add strong opening hook")` (line 1699) |
| **Mechanical Tier 2** | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `select_trait_based_items/2` | 1813-1895 | Maps traits to advice without context | `generate_enhanced_trait_advice()` fires on trait score only (line 1840) |
| **Platform Leakage** | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `generate_enhanced_gate_advice/3` | 2058-2092 | Platform-specific templates | `"Add 3-5 trending hashtags"` appears regardless of platform fit (line 2064) |
| **Abstract Tier 3** | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `generate_trait_experiment/2` | 2118-2172 | Experiment text generation | `"EXPERIMENT: Test content foundation"` abstract description (line 2157) |
| **Inappropriate Stats** | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | `generate_enhanced_trait_advice/3` | 1996-1997 | Statistics recommendation | `"Include 2-3 data points or statistics"` for all content (line 2043) |
| **No Content Pointing** | `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` | Multiple functions | Throughout | Advice generation without content reference | No functions extract quotes or reference specific content segments |

---

## C) Fixes — One Section Per Problem

### Fix 1: Content-Anchored Tier 1 Advice

**Human Editor Intent**: A good editor reads the opening lines and suggests specific improvements based on what they observe.

**Explicit Rule/Heuristic**:
```
content_opening = extract_first_two_lines(content)
IF content_opening.length < 20 OR matches_weak_patterns(content_opening) THEN
  generate_opening_specific_advice(content_opening)
ELIF lacks_call_to_action(content) AND content.length > 100 THEN
  "Add a clear call-to-action at the end to encourage engagement"
ELIF single_paragraph(content) AND content.length > 200 THEN
  "Break into 2-3 paragraphs with clear section breaks for better readability"
ELSE
  current_tier_1_template_logic()
END

weak_patterns = ["here are", "some thoughts", "i wanted to share", "this is"]
```

**Implementation Location**:
- File: `/lib/sparkline_web/controllers/api/v1/analysis_json.ex`
- Function: `select_tier_1_items/2` lines 1679-1705
- Layer: Selection + Rendering

**Behavior Delta**:
- **BEFORE**: "Add strong opening hook"
- **AFTER**: "Strengthen your opening: 'Here are some thoughts on AI...' → Try a direct question like 'What if AI could...' instead"

**Safety & Failure Modes**:
- **When NOT to apply**: Content < 30 words (too short for meaningful analysis)
- **Detection failure**: Falls back to current generic template system
- **False positives**: If weak pattern detection fails, still provides useful structural advice

**Determinism Guarantee**:
- Same opening lines → identical pattern matching → same specific advice
- Heuristics are boolean string operations (deterministic)
- Ordering preserved: same ui_priority and tier assignment rules apply

### Fix 2: Earned Tier 2 Advice (Content-Type Gating)

**Human Editor Intent**: A good editor considers whether trait-based advice fits the content type before suggesting it.

**Explicit Rule/Heuristic**:
```
content_type = classify_minimal_content_type(content)

story_indicators = ["I", "my", "when I", "my experience", "my journey"]
factual_indicators = ["data shows", "study found", "research indicates", "%", "according to"]
opinion_indicators = ["I think", "in my opinion", "personally", "I believe"]

IF trait_name == "analytical_thinking" AND content_type IN ["story", "opinion"] THEN
  suppress_trait_advice()
ELIF trait_name == "social_proof" AND content_type == "story" THEN
  replace_with("Add specific personal examples that others can relate to")
ELSE
  proceed_with_current_trait_advice()
END
```

**Implementation Location**:
- File: `/lib/sparkline_web/controllers/api/v1/analysis_json.ex`
- Function: `select_trait_based_items/2` lines 1813-1895
- Layer: Selection (filter before advice generation)

**Behavior Delta**:
- **BEFORE**: "Include 2-3 data points or statistics" (appears for personal stories)
- **AFTER**: Statistics advice only appears for content with factual claims or data-driven arguments

**Safety & Failure Modes**:
- **When NOT to apply**: Content type classification uncertain (< 40 words)
- **Detection failure**: Include trait advice (current behavior) rather than risk suppressing good advice
- **Mixed content**: Default to including advice for ambiguous cases

**Determinism Guarantee**:
- Content type based on explicit keyword/phrase matching (deterministic)
- Same indicators → same classification → identical suppression decisions
- Filtering preserves tier ordering of remaining advice items

### Fix 3: Platform-Constrained Advice

**Human Editor Intent**: A good editor knows platform conventions and never suggests LinkedIn strategies for Instagram content.

**Explicit Rule/Heuristic**:
```
platform_advice_constraints = %{
  "linkedin" => {allowed: ["professional", "industry", "thought leadership"], forbidden: ["hashtags", "casual", "trending"]},
  "instagram" => {allowed: ["visual", "hashtags", "casual"], forbidden: ["professional", "industry stats"]},
  "facebook" => {allowed: ["discussion", "community", "casual"], forbidden: ["industry", "professional"]},
  "x" => {allowed: ["trending", "concise", "hashtags"], forbidden: ["long-form", "industry"]}
}

IF advice_contains_forbidden_terms(advice, platform) THEN
  suppress_advice()
ELIF platform_mismatch_detected(advice, platform) THEN
  replace_with_platform_appropriate_alternative()
END
```

**Implementation Location**:
- File: `/lib/sparkline_web/controllers/api/v1/analysis_json.ex`
- Function: `generate_enhanced_gate_advice/3` lines 2058-2092
- Layer: Rendering (filter generated advice)

**Behavior Delta**:
- **BEFORE**: "Add 3-5 trending hashtags" appears for LinkedIn professional content
- **AFTER**: LinkedIn content gets "Include relevant industry insight or professional perspective"

**Safety & Failure Modes**:
- **When NOT to apply**: Unknown/new platform (default to cross-platform generic advice)
- **Detection failure**: Provide platform-neutral advice rather than mismatched advice
- **Edge cases**: Mixed-platform content defaults to most conservative platform constraints

**Determinism Guarantee**:
- Platform parameter is fixed input → deterministic constraint checking
- Same platform + advice combination → identical filtering decision
- Platform constraints are explicit string matching rules

### Fix 4: Procedural Tier 3 Experiments

**Human Editor Intent**: A good editor gives actionable next steps with specific instructions, not abstract experiment concepts.

**Explicit Rule/Heuristic**:
```
procedure_template = "EXPERIMENT: #{goal} - Step 1: #{action_1}. Step 2: #{action_2}. Step 3: #{measurement}."

experiment_procedures = %{
  "content_modality" => {
    step_1: "Create version with [specific change]",
    step_2: "Post and track for 24 hours",
    step_3: "Compare engagement metrics to baseline"
  },
  "platform_tactics" => {
    step_1: "Try [platform-specific approach] on next 3 posts",
    step_2: "Monitor response patterns",
    step_3: "Document which tactics generate most engagement"
  }
}

REPLACE abstract_experiment_descriptions WITH concrete_procedure_steps
ENSURE final_step_always_includes_measurement()
```

**Implementation Location**:
- File: `/lib/sparkline_web/controllers/api/v1/analysis_json.ex`
- Functions: `generate_trait_experiment/2` (lines 2118-2172) and `generate_platform_experiment/2` (lines 2214-2262)
- Layer: Rendering (replace abstract text with procedural text)

**Behavior Delta**:
- **BEFORE**: "EXPERIMENT: Test content foundation for creative format variations"
- **AFTER**: "EXPERIMENT: Format test - Step 1: Post this as bullet points. Step 2: Post similar content as numbered list tomorrow. Step 3: Compare engagement after 48 hours."

**Safety & Failure Modes**:
- **When NOT to apply**: Experiment type too complex for simple 3-step procedure
- **Procedure failure**: Use simplified 2-step format or fall back to current abstract description
- **Platform restrictions**: Adjust procedures based on platform capabilities

**Determinism Guarantee**:
- Same experiment type → same procedure template → identical step sequence
- Procedures are pre-defined templates with deterministic selection
- No generative variation or randomness

### Fix 5: Content-Type-Aware Statistics Suggestions

**Human Editor Intent**: A good editor suggests statistics for factual claims but examples/stories for personal content.

**Explicit Rule/Heuristic**:
```
statistics_appropriateness_check(content, trait_advice):
  factual_indicators = ["data", "study", "research", "statistics", "%", "according to", "report shows"]
  story_indicators = ["I", "my", "when I", "experience", "journey", "learned"]

  IF trait_advice.contains("statistics") OR trait_advice.contains("data points") THEN
    IF content.contains_any(story_indicators) AND NOT content.contains_any(factual_indicators) THEN
      REPLACE WITH "Add specific personal examples or case studies that illustrate your point"
    ELIF content.contains("opinion") OR content.contains("I think") THEN
      REPLACE WITH "Include concrete examples from your experience to support your perspective"
    END
  END
```

**Implementation Location**:
- File: `/lib/sparkline_web/controllers/api/v1/analysis_json.ex`
- Function: `generate_enhanced_trait_advice/3` lines 1996-1997 and 2043
- Layer: Rendering (conditional advice replacement)

**Behavior Delta**:
- **BEFORE**: "Include 2-3 data points or statistics" (appears for "My entrepreneurship journey taught me...")
- **AFTER**: "Add specific examples from your experience to illustrate the lessons learned"

**Safety & Failure Modes**:
- **When NOT to apply**: Content type ambiguous (mixed factual and personal elements)
- **Detection failure**: Default to example-based advice (safer than statistics for most content)
- **False classification**: Example-based advice works for both factual and story content

**Determinism Guarantee**:
- Content type detection based on explicit keyword matching
- Same keywords → same classification → identical advice replacement
- No probabilistic or ML-based classification

### Fix 6: Specific Content Pointing

**Human Editor Intent**: A good editor quotes specific text and suggests targeted improvements rather than abstract guidance.

**Explicit Rule/Heuristic**:
```
extract_quotable_content(content):
  first_line = content.split("\n")[0].trim()
  IF first_line.length > 10 AND first_line.length < 100 THEN
    opening_quote = truncate(first_line, 50)
    IF matches_weak_opening_patterns(opening_quote) THEN
      RETURN "Strengthen your opening: '#{opening_quote}' → [specific alternative]"
    END
  END

  # Check for missing CTA
  last_paragraph = content.split("\n").last().trim()
  IF NOT contains_cta_patterns(last_paragraph) AND content.length > 100 THEN
    RETURN "Add a call-to-action after: '#{truncate(last_paragraph, 40)}...'"
  END

  FALLBACK TO current_generic_advice
```

**Implementation Location**:
- File: `/lib/sparkline_web/controllers/api/v1/analysis_json.ex`
- Function: `select_tier_1_items/2` lines 1679-1705 (enhance with content extraction)
- Layer: Selection + Rendering (extract content and reference in advice)

**Behavior Delta**:
- **BEFORE**: "Add clear call-to-action"
- **AFTER**: "Add a call-to-action after: 'AI will change everything in the next decade.' → Try: 'What's your prediction for AI's impact?'"

**Safety & Failure Modes**:
- **When NOT to apply**: Content too short (< 50 words) or too long (> 500 words) for meaningful quoting
- **Quote failure**: Fall back to generic structural advice
- **Inappropriate quotes**: Skip quoting if content contains sensitive or personal information patterns

**Determinism Guarantee**:
- Same content structure → identical quote extraction → same pointed advice
- Quote extraction based on deterministic string operations
- Fixed truncation rules ensure consistent output formatting

---

## D) Allowed Micro-Heuristics (Locked List)

### Story/Opinion Detection (Minimal Implementation)
```elixir
defp classify_content_type(content) do
  story_signals = ["I", "my", "when I", "experience", "journey", "learned", "taught me"]
  factual_signals = ["data", "study", "research", "%", "according to", "statistics"]
  opinion_signals = ["I think", "believe", "opinion", "personally"]

  cond do
    contains_multiple(content, story_signals) and not contains_any(content, factual_signals) -> "story"
    contains_any(content, opinion_signals) -> "opinion"
    contains_multiple(content, factual_signals) -> "factual"
    true -> "mixed"
  end
end
```

### Hook Detection (First 1-2 Lines Only)
```elixir
defp analyze_opening(content) do
  first_two_lines = content |> String.split("\n") |> Enum.take(2) |> Enum.join(" ")

  weak_patterns = ["here are", "some thoughts", "i wanted to share", "this is about"]

  %{
    text: String.slice(first_two_lines, 0, 50),
    is_weak: String.length(first_two_lines) < 15 or contains_any(first_two_lines, weak_patterns),
    quotable: String.length(first_two_lines) >= 10 and String.length(first_two_lines) <= 100
  }
end
```

### Platform Constraint Checking
```elixir
defp platform_appropriate?(advice_text, platform) do
  constraints = %{
    "linkedin" => %{forbidden: ["hashtags", "trending", "casual"], required_tone: "professional"},
    "instagram" => %{forbidden: ["industry stats", "professional"], required_tone: "visual"},
    "facebook" => %{forbidden: ["industry"], required_tone: "conversational"}
  }

  constraint = constraints[platform]
  not (constraint && contains_any(advice_text, constraint.forbidden))
end
```

**Forbidden Heuristics**:
- Entity extraction pipelines
- Semantic role labeling
- LLM calls for content understanding
- Probabilistic classifiers
- Deep content analysis beyond first 2 lines

---

## E) Engine 1.6 Test Plan

### Test 1: Tier 1 Content Reference
**Purpose**: Prove tier 1 advice references actual content instead of generic templates
```elixir
test "tier 1 advice quotes actual content for weak openings" do
  content = "Here are some thoughts on remote work. It has many benefits and challenges."
  result = analyze_content(%{content: content, platform: "linkedin"})

  tier_1_advice = extract_tier_1_content(result)

  # ASSERTION: References actual opening
  assert String.contains?(tier_1_advice, "Here are some thoughts")

  # REGRESSION PREVENTED: Generic "Add strong opening hook" without context
  refute String.contains?(tier_1_advice, "Add strong opening hook")
end
```

### Test 2: Earned Tier 2 Advice
**Purpose**: Prove statistics only suggested for appropriate content types
```elixir
test "statistics suppressed for story content" do
  story = "My entrepreneurship journey taught me three important lessons. When I started..."
  result = analyze_content(%{content: story, platform: "linkedin"})

  all_advice = extract_all_advice_content(result)

  # ASSERTION: No statistics for personal stories
  refute contains_any(all_advice, ["statistics", "data points", "Include 2-3"])

  # REGRESSION PREVENTED: Inappropriate statistics advice for stories
end

test "statistics appear for factual content" do
  factual = "Research shows that 73% of companies struggle with remote work. Data indicates..."
  result = analyze_content(%{content: factual, platform: "linkedin"})

  analytical_advice = extract_analytical_thinking_advice(result)

  # ASSERTION: Statistics appropriate for factual content
  if analytical_advice do
    assert String.contains?(analytical_advice, "data") or String.contains?(analytical_advice, "statistics")
  end
end
```

### Test 3: Platform Constraint Compliance
**Purpose**: Prove platform advice never leaks across platforms
```elixir
test "platform advice strictly constrained" do
  professional_content = "The future of enterprise AI adoption depends on strategic implementation."

  linkedin_result = analyze_content(%{content: professional_content, platform: "linkedin"})
  instagram_result = analyze_content(%{content: professional_content, platform: "instagram"})

  linkedin_advice = extract_all_advice_content(linkedin_result)
  instagram_advice = extract_all_advice_content(instagram_result)

  # ASSERTION: No cross-platform contamination
  refute contains_any(linkedin_advice, ["hashtags", "trending", "casual"])
  refute contains_any(instagram_advice, ["industry", "professional", "enterprise"])

  # REGRESSION PREVENTED: Platform-inappropriate advice
end
```

### Test 4: Procedural Tier 3 Experiments
**Purpose**: Prove tier 3 contains actionable steps, not abstract descriptions
```elixir
test "tier 3 experiments are procedural" do
  result = analyze_content(%{content: "AI will transform business", platform: "linkedin"})
  tier_3_items = extract_tier_3_items(result)

  for experiment <- tier_3_items do
    content = experiment["content"]

    # ASSERTION: Contains step format
    assert String.contains?(content, "Step 1:") and
           (String.contains?(content, "Step 2:") or String.contains?(content, "Step 3:"))

    # REGRESSION PREVENTED: Abstract experiment descriptions
    refute String.contains?(content, "A/B testing opportunity")
    refute String.contains?(content, "Test content foundation")
  end
end
```

### Test 5: Determinism Preservation
**Purpose**: Prove engine 1.6 maintains deterministic outputs
```elixir
test "identical input produces identical output after engine 1.6" do
  content = "The future of AI in business is exciting but uncertain."
  input = %{content: content, platform: "linkedin"}

  result_1 = analyze_content(input)
  result_2 = analyze_content(input)
  result_3 = analyze_content(input)

  stratified_1 = result_1.extensions.counterfactuals.stratified
  stratified_2 = result_2.extensions.counterfactuals.stratified
  stratified_3 = result_3.extensions.counterfactuals.stratified

  # ASSERTION: Perfect determinism maintained
  assert stratified_1 == stratified_2
  assert stratified_2 == stratified_3

  # REGRESSION PREVENTED: Non-deterministic heuristics
end
```

### Test 6: Content-Type Robustness
**Purpose**: Prove content classification handles edge cases gracefully
```elixir
test "content classification graceful degradation" do
  edge_cases = [
    "",  # empty
    "AI.",  # too short
    mixed_content,  # both story and factual elements
    ambiguous_content  # unclear type
  ]

  for content <- edge_cases do
    result = analyze_content(%{content: content, platform: "linkedin"})

    # ASSERTION: No crashes, always returns valid advice
    assert is_list(result.extensions.counterfactuals.stratified.all)

    # ASSERTION: Fallback behavior preserved
    # Should default to current 1.5.x behavior for unclear cases
  end
end
```

### Test 7: No Psychometric Language Regression
**Purpose**: Ensure engine 1.6 maintains psychometric language elimination
```elixir
test "zero psychometric words in user-facing content" do
  result = analyze_content(%{content: "Business strategy content", platform: "linkedin"})

  all_content = extract_all_user_facing_content(result)
  psychometric_terms = ["conscientiousness", "extraversion", "neuroticism", "agreeableness", "openness"]

  # ASSERTION: No psychometric language in any advice
  for term <- psychometric_terms do
    refute String.contains?(all_content, term)
  end

  # REGRESSION PREVENTED: Reintroduction of psychometric language
end
```

---

## F) Versioning & Rollback Strategy

### Version Declaration: Engine 1.6.0

**Version Update Location**:
- File: `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` line 1621
- Change: `"version" => "v1.6.0"`
- Comment: "Engine 1.6: Context-aware advice, earned suggestions, procedural experiments"

### Individual Fix Rollback

Each fix can be independently reverted by targeting specific function modifications:

**Rollback Fix 1 (Content-Anchored Tier 1)**:
```bash
git log --oneline --grep="Fix 1" | head -1
git revert <commit-hash-fix-1>
# Reverts content pointing in select_tier_1_items/2
```

**Rollback Fix 2 (Earned Tier 2)**:
```bash
git log --oneline --grep="Fix 2" | head -1
git revert <commit-hash-fix-2>
# Reverts content-type filtering in select_trait_based_items/2
```

**Rollback Fix 3 (Platform Constraints)**:
```bash
git log --oneline --grep="Fix 3" | head -1
git revert <commit-hash-fix-3>
# Reverts platform filtering in generate_enhanced_gate_advice/3
```

**Rollback Fix 4 (Procedural Tier 3)**:
```bash
git log --oneline --grep="Fix 4" | head -1
git revert <commit-hash-fix-4>
# Reverts procedural templates in experiment generation
```

**Rollback Fix 5 (Statistics Gating)**:
```bash
git log --oneline --grep="Fix 5" | head -1
git revert <commit-hash-fix-5>
# Reverts statistics appropriateness checking
```

**Rollback Fix 6 (Content Pointing)**:
```bash
git log --oneline --grep="Fix 6" | head -1
git revert <commit-hash-fix-6>
# Reverts content quoting in tier 1 advice
```

### Full Rollback to Engine 1.5.x

**Complete Engine 1.6 Rollback**:
```bash
# Identify all engine 1.6 commits
git log --oneline --grep="Engine 1.6"

# Revert entire engine 1.6 implementation
git revert <start-commit>..<end-commit>

# Verify rollback
mix compile
fly deploy --app sparkline-staging --remote-only
```

### Rollback Verification

**Verification Checklist**:
1. ✅ Version field shows expected value ("v1.5.1" for full rollback)
2. ✅ Generic tier 1 advice reappears ("Add strong opening hook")
3. ✅ Statistics advice appears for story content again
4. ✅ Platform advice becomes generic/cross-platform
5. ✅ Tier 3 experiments return to abstract descriptions
6. ✅ No content-specific pointing in advice
7. ✅ All existing tests pass
8. ✅ API response structure identical to pre-1.6

**Rollback Confidence**: HIGH
- No database migrations or schema changes
- No infrastructure modifications
- Pure logic changes in rendering layer
- git revert provides clean rollback path

---

## G) Acceptance Criteria (Non-Negotiable)

### Content Intelligence Criteria

**Tier 1 Content Anchoring**:
- ✅ **≥80% of tier 1 items reference specific post segment** when weak openings or structure issues detected
- ✅ **Zero generic "Add strong opening hook" advice** when content already has compelling openings
- ✅ **Opening line quotes appear** in advice when hooks are weak (first 50 characters)

**Content-Type Awareness**:
- ✅ **Zero statistics suggestions for story posts** (identified by personal pronouns + narrative indicators)
- ✅ **Zero "data points" advice for opinion posts** (identified by "I think", "personally", etc.)
- ✅ **Statistics appear only for factual/claim-based content** (identified by "data", "study", "research")

### Platform Precision Criteria

**Platform Constraint Compliance**:
- ✅ **Zero LinkedIn advice in Instagram results** (no "professional", "industry" terms)
- ✅ **Zero Instagram advice in LinkedIn results** (no "hashtags", "trending" terms)
- ✅ **Zero Facebook advice in Twitter/X results** (no "discussion", "community" terms)
- ✅ **Platform vocabulary strictly matches platform** (professional for LinkedIn, visual for Instagram)

### Procedural Experiment Criteria

**Tier 3 Actionability**:
- ✅ **100% of tier 3 experiments contain procedural steps** ("Step 1:", "Step 2:", "Step 3:" format)
- ✅ **Zero abstract experiment descriptions** (no "A/B testing opportunity", "Test content foundation")
- ✅ **Final step always includes measurement instruction** ("Compare engagement", "Track response")

### Technical Preservation Criteria

**Contract Compliance**:
- ✅ **JSON schema validation passes** (identical structure to v1.5.1)
- ✅ **Extensions.counterfactuals.stratified.{all, tier_1, tier_2, tier_3} unchanged**
- ✅ **No new fields added** to counterfactuals contract
- ✅ **Field ordering preserved** in response structure

**Determinism Guarantee**:
- ✅ **Same input produces byte-identical output** across 5 consecutive runs
- ✅ **Micro-edits produce bounded changes** (< 25% advice variation for single word changes)
- ✅ **Ordering rules unchanged** (ui_priority → tier → impact → confidence → content)

**Performance Maintenance**:
- ✅ **Response time increase ≤ 15%** from v1.5.1 baseline
- ✅ **Memory usage increase ≤ 10%**
- ✅ **Zero new external dependencies**

### Quality Assurance Criteria

**Language Safety**:
- ✅ **Zero psychometric words in user-facing content** (conscientiousness, extraversion, neuroticism, agreeableness, openness)
- ✅ **Traits exist only in internal signal metadata**
- ✅ **Content strings use neutral, actionable language**

**Regression Prevention**:
- ✅ **All existing tests pass** without modification
- ✅ **Deterministic snapshots unchanged** where new rules do not apply
- ✅ **Platform advice never cross-contaminates**
- ✅ **No inappropriate statistics for story content**

### User Experience Criteria

**Smartness Perception**:
- ✅ **Users observe advice that clearly read their content** (quotes, references)
- ✅ **Suggestions match content type appropriateness** (examples for stories, stats for data)
- ✅ **Platform advice feels platform-native** (no cross-platform awkwardness)
- ✅ **Experiments provide clear next steps** (actionable, not abstract)

**Edge Case Handling**:
- ✅ **Graceful degradation for ambiguous content** (fallback to v1.5.1 behavior)
- ✅ **Short content handled appropriately** (< 50 words gets generic advice)
- ✅ **Mixed content types default safely** (prefer examples over statistics when unsure)

---

**Plan Status**: Ready for Engine 1.6.0 Implementation
**Risk Level**: LOW (rendering layer improvements, deterministic heuristics)
**Implementation Complexity**: MODERATE (6 targeted improvements with minimal content analysis)
**Rollback Confidence**: HIGH (git revert, no infrastructure changes)
**Production Readiness**: HIGH (after acceptance criteria validation)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
