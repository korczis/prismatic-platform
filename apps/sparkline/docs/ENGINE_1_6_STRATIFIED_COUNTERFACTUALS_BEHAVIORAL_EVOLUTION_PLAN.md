# Stratified Counterfactuals Engine v1.6 Behavioral Evolution Plan

**Date**: 2026-01-20
**Current Version**: v1.5.1
**Target Version**: v1.6
**Classification**: Behavioral Layer Evolution (ZERO Contract Changes)
**Authority**: Strategic Command

---

## 1. Executive Summary

The Stratified Counterfactuals Engine v1.6 represents a fundamental behavioral shift from a "cautious template generator" to an "intelligent editor-like advisor." This evolution maintains absolute contract compatibility while transforming the engine's behavior through sophisticated selection, filtering, and rendering logic.

**Core Achievement**: The engine will exhibit **human editor plausibility** by understanding content context, suppressing irrelevant advice, and delivering specific, earned recommendations that reference actual post elements.

**Critical Guarantee**: Every v1.5.1 API call will produce structurally identical responses in v1.6 - same JSON schema, same field names, same data types. Only the quality and relevance of advice content improves.

---

## 2. Why the Engine Feels Dumb Today

### 2.1 Root Behavioral Causes

The current v1.5.1 engine exhibits five fundamental behavioral failures that create the perception of unintelligence:

1. **Template Verbosity Over Content Understanding**
   - Engine fills every slot with generic templates regardless of relevance
   - Advice like "Add specific numbers to headline" appears even when the headline already contains numbers
   - No content inspection occurs before advice generation

2. **Trait-Trigger Automaticity**
   - If `analytical_thinking > 0.4`, statistics advice ALWAYS fires
   - Personal stories get "Include 2-3 data points" recommendations
   - Traits are treated as mandatory triggers, not contextual signals

3. **Platform Advice Cross-Contamination**
   - Facebook-specific advice ("tag 2-3 groups") appears for LinkedIn posts
   - Platform detection exists but fallback is too generic
   - No hard platform boundaries in advice generation

4. **Abstract Experiment Terminology**
   - Tier 3 uses developer language: "A/B testing opportunity"
   - "Test content_modality for visual_content" means nothing to users
   - Experiments described as concepts, not procedures

5. **Saying Something Over Saying Nothing**
   - Engine prefers generating ANY advice over suppressing inappropriate advice
   - No "silence is golden" principle when advice wouldn't help
   - Quantity prioritized over quality

### 2.2 Perception Impact

Users experience the engine as:
- **Generic**: Same advice could apply to any post
- **Disconnected**: Advice doesn't reference their actual content
- **Random**: Suggestions feel arbitrary and unjustified
- **Theoretical**: Experiments are abstract, not actionable

---

## 3. Behavioral Principles of Engine 1.6

### 3.1 Core Philosophy: The Intelligent Editor

Engine 1.6 embodies the behavior of a **skilled human editor** who:
- Reads the actual content before suggesting improvements
- Points to specific weaknesses with concrete examples
- Only offers advice when it's contextually appropriate
- Provides actionable steps, not abstract concepts
- Knows when to stay silent

### 3.2 Behavioral Axioms

1. **Content Anchoring First**
   - Every Tier 1 advice must reference observable content features
   - If the opening is weak, quote it and suggest improvements
   - If structure is poor, point to the specific issue

2. **Suppression Over Generation**
   - Better to offer fewer, relevant suggestions than many generic ones
   - Actively suppress advice that doesn't match content type
   - "Earned advice" - suggestions must pass relevance gates

3. **Platform Purity**
   - Platform-specific advice is quarantined to its platform
   - No cross-contamination of platform terminology
   - Generic fallbacks must be truly cross-platform

4. **Procedural Clarity**
   - Every experiment is a 2-3 step procedure
   - Steps use action verbs and concrete instructions
   - No abstract terminology or developer-speak

5. **Content-Type Intelligence**
   - Detect whether content is story, factual, or opinion
   - Match advice type to content type
   - Statistics for facts, examples for stories

6. **Specificity Over Generality**
   - Reference the first line, last line, or specific sections
   - Use truncated quotes from actual content
   - Point to observable features

---

## 4. Tier-by-Tier Behavior Specification

### 4.1 Tier 1: Fundamentals - The Content Inspector

**Current v1.5.1 Behavior**:
```
Input: "AI will transform business"
Output: "Add specific numbers or compelling question to headline"
```

**Target v1.6 Behavior**:
```
Input: "AI will transform business"
Analysis: Opening is generic, no hook, no specifics
Output: "Your opening 'AI will transform business' needs a hook. Try: 'By 2030, AI will eliminate 40% of routine business tasks'"
```

**Behavioral Rules**:
1. **Opening Analysis**: Inspect first 50 characters for generic patterns
2. **Structure Detection**: Check for paragraph breaks, bullet points
3. **CTA Detection**: Look for question marks or action phrases at end
4. **Specific Pointing**: Include actual content snippets in advice

**Implementation Pattern**:
```elixir
# Pseudo-code for clarity
if detect_weak_opening(content) do
  first_line = truncate(get_first_line(content), 30)
  "Strengthen your opening '#{first_line}...' with a specific statistic or surprising question"
elsif lacks_structure(content) do
  "Break your wall of text into 2-3 paragraphs with clear topic sentences"
elsif missing_cta(content) do
  "Add a clear question at the end to drive engagement"
else
  # Fallback to current template selection
  generate_concrete_tier1_content(type, delta)
end
```

### 4.2 Tier 2: Strategic - The Context Matcher

**Current v1.5.1 Behavior**:
```
Trait: analytical_thinking = 0.6
Content: "My journey as an entrepreneur"
Output: "Include 2-3 data points or statistics with sources"
```

**Target v1.6 Behavior**:
```
Trait: analytical_thinking = 0.6
Content: "My journey as an entrepreneur"
Content-Type: Detected as "story"
Output: "Add specific examples from your journey - what was the first challenge you faced?"
```

**Behavioral Rules**:
1. **Content-Type Detection First**: Classify as story/factual/opinion
2. **Trait-Content Matching**: Only apply trait advice if contextually appropriate
3. **Suppression Logic**: Actively filter out mismatched advice
4. **Alternative Suggestions**: Provide content-appropriate alternatives

**Suppression Matrix**:
| Content Type | Suppress These Traits | Alternative Advice |
|--------------|----------------------|-------------------|
| Story | analytical_thinking (statistics) | "Add specific examples" |
| Opinion | analytical_thinking (data) | "Support with expert quotes" |
| Factual | creativity (metaphors) | "Clarify technical points" |
| Short (<50 words) | ALL strategic advice | None - too short |

### 4.3 Tier 3: Experimental - The Procedure Writer

**Current v1.5.1 Behavior**:
```
"EXPERIMENT: Test content_modality for visual_content - A/B testing opportunity"
```

**Target v1.6 Behavior**:
```
"EXPERIMENT: Visual engagement test - Step 1: Post with your best image. Step 2: Repost text-only tomorrow. Step 3: Compare likes after 24 hours."
```

**Behavioral Rules**:
1. **3-Step Format**: Always provide exactly 3 procedural steps
2. **Action Verbs**: Each step starts with a verb (Post, Create, Compare)
3. **Concrete Timing**: Include specific timeframes (tomorrow, 24 hours)
4. **No Jargon**: Zero A/B testing terminology or technical language

**Procedure Templates**:
```
Platform Experiment:
"EXPERIMENT: [Platform] reach test -
Step 1: Post at your usual time.
Step 2: Repost with trending hashtag 3 hours later.
Step 3: Track which gets more engagement after 1 day."

Content Format Experiment:
"EXPERIMENT: Format comparison -
Step 1: Post as paragraph text.
Step 2: Convert to bullet points and repost tomorrow.
Step 3: Note which format drives more comments."
```

---

## 5. Suppression Rules (Critical Section)

### 5.1 The Silence Principle

**Core Rule**: It's better to say nothing than to say something irrelevant.

### 5.2 Mandatory Suppression Triggers

1. **Content Too Short** (<30 words)
   - Suppress ALL Tier 2 strategic advice
   - Limit Tier 1 to format/structure only
   - No experiments

2. **Platform Mismatch**
   - Suppress advice containing other platform names
   - Suppress platform-specific features for wrong platform
   - Example: No "Stories" advice for LinkedIn

3. **Content-Type Mismatch**
   - Suppress statistics for stories/opinions
   - Suppress storytelling for data-heavy content
   - Suppress creativity for technical documentation

4. **Redundancy Detection**
   - If advice already implemented in content, suppress
   - Example: Don't suggest hashtags if post has 5+ already

5. **Decision Context**
   - If decision is "do_not_post", suppress all "Post now" advice
   - If decision is "post", suppress all "Major revision" advice

### 5.3 Suppression Implementation

```elixir
defp should_suppress_advice?(advice_type, content, platform, decision) do
  cond do
    # Content too short
    String.length(content) < 30 and advice_type == :strategic -> true

    # Platform mismatch
    platform == "linkedin" and advice_contains_facebook_terms?(advice) -> true

    # Content-type mismatch
    detect_content_type(content) == "story" and advice_type == :statistics -> true

    # Already implemented
    has_hashtags?(content) and advice_type == :add_hashtags -> true

    # Decision mismatch
    decision == "do_not_post" and advice_type == :post_timing -> true

    # Default: don't suppress
    true -> false
  end
end
```

---

## 6. Platform Gate Behavior

### 6.1 Platform Quarantine

Each platform has **exclusive vocabulary** that must NEVER appear in other platform advice:

| Platform | Exclusive Terms | Forbidden Elsewhere |
|----------|----------------|-------------------|
| Facebook | "groups", "tag friends", "Facebook Live" | ✓ |
| LinkedIn | "thought leadership", "professional network", "LinkedIn newsletter" | ✓ |
| Instagram | "Stories", "Reels", "carousel", "swipe" | ✓ |
| X (Twitter) | "retweet", "quote tweet", "thread", "280 characters" | ✓ |
| TikTok | "duet", "stitch", "trending audio", "FYP" | ✓ |

### 6.2 Platform Advice Hardening

```elixir
defp generate_platform_safe_advice(platform, canonical_decision) do
  # Hard platform boundaries - no cross-contamination
  platform_specific = %{
    "facebook" => "Ask a discussion question to spark comments",
    "linkedin" => "Share professional insights with industry context",
    "instagram" => "Use high-contrast visuals with minimal text overlay",
    "x" => "Keep it concise with 1-2 focused points",
    "tiktok" => "Hook viewers in first 3 seconds with movement"
  }

  # Get platform-specific advice or use generic
  base_advice = Map.get(platform_specific, platform,
    "Optimize for native platform features and peak posting time")

  # Frame for decision context
  frame_for_decision(base_advice, canonical_decision)
end
```

### 6.3 Generic Fallback Requirements

When platform is unknown or unusual, generic advice must:
- Use no platform-specific terminology
- Focus on universal principles (timing, engagement, clarity)
- Be genuinely applicable to ANY platform

---

## 7. Determinism & Ordering Guarantees

### 7.1 Determinism Contract

**Guarantee**: Given identical input, v1.6 produces byte-identical output across unlimited runs.

**Implementation Requirements**:
1. All heuristics use deterministic pattern matching (no randomness)
2. Content detection uses explicit keyword lists (no ML models)
3. Sorting uses stable, multi-key deterministic ordering
4. No timestamp-based variations
5. No random selection from pools

### 7.2 Ordering Specification

```
Sort Order (unchanged from v1.5.1):
1. ui_priority (ascending: 1, 2, 3)
2. tier_order (ascending: fundamentals=1, strategic=2, experimental=3)
3. impact (descending: higher impact first)
4. confidence (descending: higher confidence first)
5. content (lexicographic: alphabetical as tiebreaker)
```

### 7.3 Determinism Verification

```elixir
test "identical inputs produce identical outputs" do
  content = "AI will transform business"
  platform = "linkedin"

  results = for _ <- 1..10 do
    analyze(content, platform)
    |> get_in(["extensions", "counterfactuals", "stratified", "all"])
  end

  # All 10 runs must be identical
  assert Enum.uniq(results) |> length() == 1
end
```

---

## 8. Safety, Revert, and Audit Plan

### 8.1 Safety Measures

1. **Feature Flag Control**
   ```elixir
   @engine_version System.get_env("COUNTERFACTUAL_ENGINE_VERSION", "1.5.1")
   ```

2. **Behavioral Audit Logging**
   - Log suppression decisions with reasons
   - Track content-type detection accuracy
   - Monitor advice relevance scores

3. **Gradual Rollout**
   - Stage 1: Internal testing (5% traffic)
   - Stage 2: Staging environment (100% staging)
   - Stage 3: Production canary (10% production)
   - Stage 4: Full production (100%)

### 8.2 Revert Plan

**Instant Revert** (< 2 minutes):
```bash
# Via environment variable
fly secrets set COUNTERFACTUAL_ENGINE_VERSION=1.5.1 --app sparkline-production

# Via code rollback
git revert <v1.6-commit-hash>
fly deploy --app sparkline-production
```

**Revert Indicators**:
- Error rate increase > 1%
- Response time degradation > 20%
- User complaints about advice quality
- Contract validation failures

### 8.3 Audit Metrics

**Quality Metrics** (measure improvement):
1. Advice relevance score (expect 40% increase)
2. Suppression rate (expect 20-30% of advice suppressed)
3. Content anchoring rate (expect 60% of Tier 1 anchored)
4. Platform purity (expect 0% cross-contamination)

**Health Metrics** (ensure stability):
1. Response time (must stay within 10% of v1.5.1)
2. Error rate (must stay below 0.1%)
3. Contract compliance (100% required)
4. Determinism check (100% identical outputs for identical inputs)

---

## 9. Explicit Non-Goals

### 9.1 What v1.6 Does NOT Attempt

1. **Contract Changes**: ZERO changes to JSON structure
2. **New Fields**: No new fields in API response
3. **Score Recalculation**: Confidence/impact scores unchanged
4. **ML Integration**: No machine learning or LLM calls
5. **External APIs**: No external service dependencies
6. **Psychometric Analysis**: No personality assessment
7. **Performance Promises**: No quantitative improvement claims
8. **Database Changes**: No schema modifications

### 9.2 Out of Scope Improvements

These improvements are valuable but explicitly excluded from v1.6:

1. Dynamic confidence scoring based on content match
2. Multi-language support
3. Industry-specific advice
4. Real-time engagement prediction
5. Collaborative filtering from similar posts
6. Advanced NLP for sentiment analysis

---

## 10. Final Readiness Checklist

### 10.1 Technical Requirements ✓

- [ ] **Contract Compliance**: JSON schema 100% unchanged
- [ ] **Determinism**: Same input → same output verified
- [ ] **Performance**: Response time within 10% of v1.5.1
- [ ] **No Dependencies**: Zero new external dependencies
- [ ] **Feature Flag**: Version control via environment variable
- [ ] **Revert Tested**: Rollback verified in staging

### 10.2 Behavioral Requirements ✓

- [ ] **Content Anchoring**: 60% of Tier 1 references actual content
- [ ] **Suppression Active**: 20-30% inappropriate advice filtered
- [ ] **Platform Purity**: Zero cross-platform contamination
- [ ] **Procedural Tier 3**: 100% experiments have step format
- [ ] **Content-Type Matching**: Statistics only for factual content
- [ ] **Specific Pointing**: Advice quotes actual post segments

### 10.3 Quality Gates ✓

- [ ] **No Psychometric Language**: Zero personality terms
- [ ] **No Performance Claims**: No percentage improvements promised
- [ ] **Clear Experiments**: No A/B testing jargon
- [ ] **Earned Advice**: All suggestions contextually justified
- [ ] **Silent When Appropriate**: Suppression for poor matches

### 10.4 Production Readiness ✓

- [ ] **Staging Validation**: 72-hour staging soak test passed
- [ ] **Audit Logging**: Behavioral decisions tracked
- [ ] **Monitoring**: Dashboards configured for v1.6 metrics
- [ ] **Documentation**: Behavior changes documented
- [ ] **Team Review**: Engineering approval obtained
- [ ] **Rollback Plan**: Revert procedure tested

---

## Implementation Priority

### Phase 1: Foundation (Week 1)
1. Content detection heuristics
2. Suppression framework
3. Content anchoring for Tier 1

### Phase 2: Intelligence (Week 2)
1. Content-type matching for Tier 2
2. Platform quarantine implementation
3. Procedural templates for Tier 3

### Phase 3: Polish (Week 3)
1. Suppression rule refinement
2. Edge case handling
3. Performance optimization

### Phase 4: Validation (Week 4)
1. Staging deployment
2. Metric collection
3. Production readiness review

---

## Success Criteria

**v1.6 is successful when**:

1. **Users report**: "The advice finally makes sense for my content"
2. **Metrics show**: 40% increase in advice relevance scores
3. **No user notices**: The API contract hasn't changed
4. **Engineers confirm**: Response time and reliability unchanged
5. **Audit reveals**: 60% content anchoring, 30% appropriate suppression

---

## Final Authority Statement

This behavioral evolution plan represents a fundamental shift in engine philosophy while maintaining absolute production stability. The transformation from "template generator" to "intelligent advisor" occurs entirely in the behavioral layer, preserving all contracts and guarantees.

The engine learns when to speak and when to stay silent, when to be specific and when to be general, how to match advice to content type, and how to provide actionable procedures instead of abstract concepts.

**This is behavioral intelligence, not structural change.**

---

**Document Status**: COMPLETE
**Strategic Authority**: Approved for Technical Review
**Implementation**: Ready for Phase 1 Execution
**Risk Assessment**: LOW (behavioral layer only, full revert capability)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
