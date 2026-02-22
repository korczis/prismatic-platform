# Stratified Counterfactuals Engine Behavior v1.6 Tactical Implementation Plan

**Date**: 2026-01-20
**Current Version**: v1.5.1 (Contract-Stable, Production)
**Target Version**: Engine Behavior v1.6
**Implementation Lead**: Engineering Team
**Review Required**: Senior Engineering Approval
**Authority**: Tactical Command

---

## 1. Scope & Invariants

### 1.1 Contract Invariants (MUST NOT CHANGE)

**Location**: `/lib/sparkline_web/controllers/api/v1/analysis_json.ex`

| Invariant | Current Implementation | Protection Strategy |
|-----------|------------------------|-------------------|
| **JSON Schema** | Lines 1567-1659: `generate_stratified_counterfactuals/3` | No structural changes to output maps |
| **Field Names** | All existing fields in counterfactual items | Add new fields only, never rename/remove |
| **Type Contracts** | String/number/boolean types preserved | Type validation in sanitizer |
| **Array Structure** | tier_1, tier_2, tier_3, all arrays | Keep array generation logic intact |
| **Ordering Logic** | 5-level sort (ui_priority, tier, impact, confidence, lexical) | Preserve sort_by logic exactly |
| **Engine Version** | Lines 1283, 1393: "1.3.0" | Update to "1.6.0" only in meta field |

### 1.2 Behavioral Scope (CAN CHANGE)

| Component | Location | Safe Modification Zone |
|-----------|----------|----------------------|
| **Tier 1 Selection** | Lines 1674-1719: `select_tier_1_items/2` | Content generation, filtering, quoting logic |
| **Tier 2 Selection** | Lines 1749-1756, 1813-1966 | Suppression logic, context matching |
| **Tier 3 Selection** | Lines 1759-1794 | Procedure format, concrete steps |
| **Content Generation** | Lines 1722-1746, 1970-2048 | Advice text, specificity, anchoring |
| **Sanitization** | `/lib/sparkline/analysis/counterfactual_sanitizer.ex` | Suppression rules, vocabulary filters |
| **Platform Gating** | Lines 1898-1966: gate selection | Vocabulary quarantine, threshold hardening |

---

## 2. Behavioral Delta: v1.5.1 → v1.6

### 2.1 Tier 1 Transformation: Generic → Content-Anchored

**Current v1.5.1** (Lines 1722-1746):
```elixir
defp generate_concrete_tier1_content(type, _delta) do
  case type do
    "headline" -> "Add specific numbers or compelling question to headline"
    "format" -> "Convert to bullet points or numbered list with clear section breaks"
    # ... generic templates
  end
end
```

**Target v1.6**:
```elixir
defp generate_concrete_tier1_content(type, _delta, content_analysis) do
  case type do
    "headline" when content_analysis.weak_opening ->
      quote = String.slice(content_analysis.opening, 0, 30)
      "Strengthen opening: '#{quote}...' → Try specific insight instead"

    "headline" -> nil  # SUPPRESS if opening already strong

    "format" when content_analysis.structure_score < 0.5 ->
      "Frontload conclusion: Main point in paragraph #{content_analysis.main_point_location} — move to paragraph 1"

    # ... content-specific advice with suppression
  end
end
```

### 2.2 Tier 2 Transformation: Trait-Dumping → Context-Matched

**Current v1.5.1** (Lines 1813-1853):
```elixir
defp select_trait_based_items(traits, canonical_decision) when is_map(traits) do
  # Always generates trait advice if signals present
  filtered_traits
  |> Enum.map(fn {trait_key, trait_value} ->
    %{
      "content" => generate_enhanced_trait_advice(trait_key, trait_value, canonical_decision)
      # ... always returns advice
    }
  end)
end
```

**Target v1.6**:
```elixir
defp select_trait_based_items(traits, canonical_decision, content_context) when is_map(traits) do
  filtered_traits
  |> Enum.filter(fn {trait_key, trait_value} ->
    # NEW: Context matching before advice generation
    trait_advice_appropriate_for_content?(trait_key, content_context)
  end)
  |> Enum.map(fn {trait_key, trait_value} ->
    advice = generate_contextual_trait_advice(trait_key, trait_value, content_context)
    if advice do
      %{"content" => advice, ...}
    else
      nil  # SUPPRESS inappropriate advice
    end
  end)
  |> Enum.reject(&is_nil/1)
end
```

### 2.3 Tier 3 Transformation: Abstract → Procedural

**Current v1.5.1** (Example from tests):
```elixir
"content" => "EXPERIMENT: Try storytelling approaches"
```

**Target v1.6**:
```elixir
"content" => "Step 1: Identify one moment of change in your topic. Step 2: Open with that moment as a story. Step 3: Track if comments increase by 20%"
```

---

## 3. Tier-by-Tier Implementation Plan

### 3.1 Tier 1 Implementation: Content Inspector

**Files to Modify**:
- `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` (Lines 1674-1746)
- NEW: `/lib/sparkline/analysis/content_analyzer.ex` (create)

**Phase 1: Content Analysis Module**
```elixir
# NEW FILE: /lib/sparkline/analysis/content_analyzer.ex
defmodule Sparkline.Analysis.ContentAnalyzer do
  @moduledoc """
  Analyzes user content for v1.6 content-anchored advice generation.
  """

  def analyze_content(text) when is_binary(text) do
    %{
      opening: extract_opening(text),
      weak_opening: detect_weak_opening(text),
      main_point_location: find_main_point_paragraph(text),
      structure_score: calculate_structure_score(text),
      content_type: classify_content_type(text),  # story/factual/opinion
      has_statistics: contains_statistics?(text),
      has_personal_story: contains_personal_story?(text)
    }
  end

  defp extract_opening(text) do
    text |> String.split("\n") |> List.first() |> String.slice(0, 50)
  end

  defp detect_weak_opening(text) do
    opening = extract_opening(text)
    weak_patterns = ["Here are", "I wanted to", "Some thoughts", "This is about"]
    Enum.any?(weak_patterns, &String.starts_with?(opening, &1))
  end

  # ... implementation details
end
```

**Phase 2: Modify Tier 1 Selection** (Lines 1674-1719)
```elixir
defp select_tier_1_items(legacy_counterfactuals, canonical_decision, content_text) do
  # NEW: Analyze content first
  content_analysis = ContentAnalyzer.analyze_content(content_text)

  legacy_counterfactuals
  |> Enum.with_index(fn item, index ->
    # NEW: Check if advice applies to this content
    if should_generate_tier1_advice?(item["type"], content_analysis) do
      content = generate_anchored_tier1_content(item["type"], item["delta"], content_analysis)
      if content do
        %{
          "type" => item["type"],
          "content" => frame_for_decision(content, canonical_decision),
          # ... rest of fields
        }
      else
        nil  # SUPPRESS
      end
    else
      nil  # SUPPRESS
    end
  end)
  |> Enum.reject(&is_nil/1)  # Remove suppressed items
  |> deduplicate_by_intent()  # NEW: Intent deduplication
  |> Enum.take(3)
end
```

### 3.2 Tier 2 Implementation: Context Matcher

**Files to Modify**:
- `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` (Lines 1749-1966)
- `/lib/sparkline/analysis/counterfactual_sanitizer.ex` (suppression rules)

**Phase 1: Suppression Matrix Implementation**
```elixir
# ADD to /lib/sparkline/analysis/counterfactual_sanitizer.ex
def should_suppress_trait_advice?(trait_type, content_type) do
  suppression_matrix = %{
    "personal_story" => ["statistics", "citations", "formal_structure"],
    "factual_analysis" => ["personal_anecdote", "emotional_appeal"],
    "opinion" => ["objective_neutrality"]
  }

  suppressions = Map.get(suppression_matrix, content_type, [])
  trait_category = categorize_trait_advice(trait_type)
  trait_category in suppressions
end
```

**Phase 2: Context-Aware Trait Selection** (Lines 1813-1853)
```elixir
defp select_trait_based_items(traits, canonical_decision, content_text) do
  content_type = ContentAnalyzer.classify_content_type(content_text)

  trait_values = extract_all_trait_values(traits)
  |> Enum.filter(fn {trait_key, value} ->
    is_number(value) and value > 0.0 and value < 0.85 and
    # NEW: Context filter
    not CounterfactualSanitizer.should_suppress_trait_advice?(trait_key, content_type)
  end)
  |> Enum.filter(fn {trait_key, _value} ->
    # NEW: Multiple signal requirement
    has_multiple_supporting_signals?(trait_key, traits)
  end)
  # ... rest of logic
end
```

### 3.3 Tier 3 Implementation: Procedure Writer

**Files to Modify**:
- `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` (Lines 1759-1794, 2049-2118)

**Phase 1: Procedure Templates**
```elixir
# MODIFY Lines 2049-2118
defp generate_trait_experiment(traits, canonical_decision) do
  # OLD: "EXPERIMENT: Try different emotional appeal strategies"

  # NEW: 3-step procedure format
  %{
    "type" => "trait_enhancement_experiment",
    "content" => frame_for_decision(
      "Step 1: List 3 emotions your audience might feel about your topic. " <>
      "Step 2: Add one emotion word to your opening sentence. " <>
      "Step 3: Compare engagement metrics before/after change",
      canonical_decision
    ),
    "tier" => "experimental",
    # ... rest of fields
  }
end
```

**Phase 2: Safe Experiment Validation**
```elixir
defp is_safe_experiment?(experiment_type, content_context) do
  unsafe_experiments = %{
    "controversial_content" => ["polarization_experiment"],
    "professional_content" => ["casual_tone_experiment"],
    "personal_story" => ["statistical_experiment"]
  }

  unsafe = Map.get(unsafe_experiments, content_context.type, [])
  experiment_type not in unsafe
end
```

---

## 4. Suppression Engine Implementation

### 4.1 Core Suppression Module

**NEW FILE**: `/lib/sparkline/analysis/suppression_engine.ex`
```elixir
defmodule Sparkline.Analysis.SuppressionEngine do
  @moduledoc """
  v1.6 Suppression Engine - Implements mandatory suppression rules.
  Default action: SUPPRESS unless explicitly allowed.
  """

  # Master suppression decision
  def should_suppress?(advice_item, context) do
    cond do
      content_type_mismatch?(advice_item, context) ->
        {:suppress, :content_type_mismatch}

      insufficient_evidence?(advice_item, context) ->
        {:suppress, :insufficient_evidence}

      platform_vocabulary_violation?(advice_item, context) ->
        {:suppress, :platform_violation}

      generic_fallback?(advice_item) ->
        {:suppress, :generic_fallback}

      redundant_with_content?(advice_item, context) ->
        {:suppress, :redundancy}

      true ->
        {:allow, :passed_all_checks}
    end
  end

  defp content_type_mismatch?(item, context) do
    # Implementation of suppression matrix
    case {context.content_type, item["advice_type"]} do
      {"personal_story", "statistical_support"} -> true
      {"factual_analysis", "emotional_appeal"} -> true
      {"opinion", "objective_neutrality"} -> true
      _ -> false
    end
  end

  defp insufficient_evidence?(item, context) do
    signal_strength = item["signal_value"] || 0.0
    confidence_threshold = get_confidence_threshold(item["tier"])

    signal_strength < confidence_threshold or
    (item["tier"] == "strategic" and context.supporting_signals < 2)
  end

  defp platform_vocabulary_violation?(item, context) do
    platform_exclusive_terms = %{
      "twitter" => ["thread", "tweet storm", "hashtag strategy"],
      "linkedin" => ["professional tone", "industry insight"],
      "facebook" => ["group engagement", "community sharing"],
      "instagram" => ["visual storytelling", "carousel format"]
    }

    # Check for cross-contamination
    other_platforms = Map.keys(platform_exclusive_terms) -- [context.platform]

    Enum.any?(other_platforms, fn platform ->
      terms = Map.get(platform_exclusive_terms, platform, [])
      Enum.any?(terms, &String.contains?(item["content"], &1))
    end)
  end

  defp generic_fallback?(item) do
    generic_patterns = [
      ~r/^Add\s+(?!specific)/i,
      ~r/^Improve\s+(?!by)/i,
      ~r/^Try\s+different/i,
      ~r/^Experiment\s+with/i
    ]

    content = item["content"] || ""
    Enum.any?(generic_patterns, &Regex.match?(&1, content))
  end

  defp redundant_with_content?(item, context) do
    case item["type"] do
      "headline" when context.has_strong_opening -> true
      "structure" when context.structure_score > 0.8 -> true
      "statistics" when context.has_statistics -> true
      _ -> false
    end
  end

  defp get_confidence_threshold(tier) do
    case tier do
      "fundamentals" -> 0.5
      "strategic" -> 0.7
      "experimental" -> 0.6
      _ -> 0.8
    end
  end
end
```

### 4.2 Integration Points

**Modify** `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` (Line 1567):
```elixir
defp generate_stratified_counterfactuals(response, canonical_decision, content_text) do
  # NEW: Initialize suppression context
  suppression_context = %{
    content_type: ContentAnalyzer.classify_content_type(content_text),
    platform: response["platform_intelligence"]["platform"],
    content_analysis: ContentAnalyzer.analyze_content(content_text),
    supporting_signals: count_supporting_signals(response)
  }

  # Generate with suppression
  tier_1_items = select_tier_1_items(
    response["counterfactuals"] || [],
    canonical_decision,
    content_text
  )
  |> apply_suppression_engine(suppression_context, "tier_1")
  |> CounterfactualSanitizer.sanitize_all()

  # ... similar for tier_2 and tier_3
end

defp apply_suppression_engine(items, context, tier) do
  items
  |> Enum.map(fn item ->
    case SuppressionEngine.should_suppress?(item, context) do
      {:suppress, reason} ->
        log_suppression(item, reason)
        nil
      {:allow, _} ->
        item
    end
  end)
  |> Enum.reject(&is_nil/1)
end
```

---

## 5. Platform Vocabulary Quarantine

### 5.1 Vocabulary Dictionaries

**NEW FILE**: `/lib/sparkline/analysis/platform_vocabulary.ex`
```elixir
defmodule Sparkline.Analysis.PlatformVocabulary do
  @moduledoc """
  Platform-specific vocabulary quarantine for v1.6.
  Zero cross-contamination policy.
  """

  @platform_exclusive %{
    "twitter" => %{
      allowed: ["thread", "tweet", "retweet", "quote tweet", "hashtag"],
      forbidden: ["professional network", "carousel", "group"]
    },
    "linkedin" => %{
      allowed: ["professional", "industry", "network", "connection", "article"],
      forbidden: ["tweet", "story", "reel", "hashtag"]
    },
    "facebook" => %{
      allowed: ["group", "community", "share", "reaction"],
      forbidden: ["tweet", "professional network", "story highlights"]
    },
    "instagram" => %{
      allowed: ["story", "reel", "carousel", "visual", "filter"],
      forbidden: ["tweet", "article", "professional", "group discussion"]
    }
  }

  def sanitize_for_platform(content, platform) do
    vocabulary = Map.get(@platform_exclusive, platform, %{})
    forbidden = Map.get(vocabulary, :forbidden, [])

    # Remove forbidden terms
    Enum.reduce(forbidden, content, fn term, acc ->
      String.replace(acc, term, "", global: true)
    end)
    |> String.trim()
  end

  def validate_platform_compliance(content, platform) do
    vocabulary = Map.get(@platform_exclusive, platform, %{})
    forbidden = Map.get(vocabulary, :forbidden, [])

    not Enum.any?(forbidden, &String.contains?(content, &1))
  end
end
```

### 5.2 Integration with Sanitizer

**Modify** `/lib/sparkline/analysis/counterfactual_sanitizer.ex`:
```elixir
def sanitize_counterfactual(item, platform \\ nil) when is_map(item) do
  item
  |> sanitize_content()
  |> sanitize_signal_source()
  |> sanitize_explanation()
  |> remove_percentage_from_all_fields()
  |> sanitize_platform_vocabulary(platform)  # NEW
end

defp sanitize_platform_vocabulary(item, nil), do: item
defp sanitize_platform_vocabulary(item, platform) do
  content = Map.get(item, "content", "")

  if PlatformVocabulary.validate_platform_compliance(content, platform) do
    item
  else
    clean_content = PlatformVocabulary.sanitize_for_platform(content, platform)
    Map.put(item, "content", clean_content)
  end
end
```

---

## 6. Determinism Guarantees

### 6.1 Deterministic Content Analysis

**Ensure in** `/lib/sparkline/analysis/content_analyzer.ex`:
```elixir
defp extract_opening(text) do
  # Use character positions, not regex
  lines = String.split(text, "\n", parts: 2)
  first_line = List.first(lines, "")
  String.slice(first_line, 0, 50)  # Fixed character count
end

defp classify_content_type(text) do
  # Use word counts and fixed thresholds
  word_count = length(String.split(text))
  personal_pronouns = count_personal_pronouns(text)

  cond do
    personal_pronouns / word_count > 0.05 -> "personal_story"
    contains_citations?(text) -> "factual_analysis"
    true -> "opinion"
  end
end
```

### 6.2 Stable Sorting Preservation

**Verify in** `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` (Lines 1652-1659):
```elixir
# DO NOT MODIFY THIS SORTING LOGIC
all_items
|> Enum.sort_by(fn item ->
  {
    -(item["ui_priority"] || 999),
    tier_order(item["tier"]),
    -(item["impact_score"] || item["delta"] || 0.0),
    -(item["confidence_score"] || item["confidence"] || 0.0),
    item["content"] || ""  # Lexical tiebreaker
  }
end)
```

### 6.3 Threshold Constants

**Define in** `/lib/sparkline/analysis/constants.ex`:
```elixir
defmodule Sparkline.Analysis.Constants do
  @moduledoc "Fixed thresholds for deterministic behavior"

  # Confidence thresholds (never change these values)
  @tier_1_threshold 0.5
  @tier_2_threshold 0.7
  @tier_3_threshold 0.6

  # Platform gate thresholds
  @platform_gate_low 0.3
  @platform_gate_high 0.7

  # Suppression thresholds
  @weak_signal_threshold 0.4
  @strong_signal_threshold 0.8

  def get_threshold(key), do: ...
end
```

---

## 7. Rollout & Safety Implementation

### 7.1 Feature Flag Configuration

**Add to** `/config/runtime.exs`:
```elixir
config :sparkline, :counterfactuals,
  v1_6_enabled: System.get_env("STRATIFIED_COUNTERFACTUALS_V1_6_ENABLED", "false") == "true",
  suppression_enabled: System.get_env("STRATIFIED_COUNTERFACTUALS_SUPPRESSION_ENABLED", "false") == "true",
  audit_mode: System.get_env("STRATIFIED_COUNTERFACTUALS_AUDIT_MODE", "true") == "true"
```

**Modify** `/lib/sparkline_web/controllers/api/v1/analysis_json.ex` (Line 1564):
```elixir
defp stratified_counterfactuals_enabled?() do
  # Check v1.6 flag first, fallback to v1.5.1
  if Application.get_env(:sparkline, :counterfactuals)[:v1_6_enabled] do
    true  # Use v1.6 behavior
  else
    System.get_env("STRATIFIED_COUNTERFACTUALS") == "true"  # v1.5.1
  end
end

defp engine_behavior_version() do
  if Application.get_env(:sparkline, :counterfactuals)[:v1_6_enabled] do
    "1.6.0"
  else
    "1.3.0"  # Current version
  end
end
```

### 7.2 Audit Logging

**Add to suppression engine**:
```elixir
defp log_suppression(item, reason) do
  if Application.get_env(:sparkline, :counterfactuals)[:audit_mode] do
    Logger.info("v1.6_suppression", %{
      item_type: item["type"],
      tier: item["tier"],
      reason: reason,
      content_preview: String.slice(item["content"] || "", 0, 50)
    })
  end
end

defp log_behavior_change(v1_5_output, v1_6_output) do
  if Application.get_env(:sparkline, :counterfactuals)[:audit_mode] do
    Logger.info("v1.6_behavior_delta", %{
      v1_5_count: length(v1_5_output),
      v1_6_count: length(v1_6_output),
      suppression_rate: calculate_suppression_rate(v1_5_output, v1_6_output),
      content_anchoring_rate: calculate_anchoring_rate(v1_6_output)
    })
  end
end
```

### 7.3 Circuit Breaker

**Add to** `/lib/sparkline/analysis/circuit_breaker.ex`:
```elixir
defmodule Sparkline.Analysis.CircuitBreaker do
  use GenServer

  @error_threshold 0.01  # 1% error rate triggers
  @response_time_threshold 2.0  # 2x baseline triggers

  def check_health() do
    metrics = collect_metrics()

    cond do
      metrics.error_rate > @error_threshold ->
        trigger_rollback(:high_error_rate)

      metrics.avg_response_time > baseline_response_time() * @response_time_threshold ->
        trigger_rollback(:slow_response)

      true ->
        :healthy
    end
  end

  defp trigger_rollback(reason) do
    Logger.error("v1.6 circuit breaker triggered", reason: reason)
    Application.put_env(:sparkline, [:counterfactuals, :v1_6_enabled], false)
    :rolled_back
  end
end
```

---

## 8. Revert Plan

### 8.1 Immediate Revert Process (< 2 minutes)

**Step 1: Disable Feature Flag (30 seconds)**
```bash
# On production server or via environment management
export STRATIFIED_COUNTERFACTUALS_V1_6_ENABLED=false
```

**Step 2: Restart Application (60 seconds)**
```bash
# Rolling restart for zero downtime
kubectl rollout restart deployment/sparkline-web
# OR for Fly.io
fly apps restart sparkline
```

**Step 3: Verify Revert (30 seconds)**
```bash
curl -X POST https://api.sparkline.com/api/v1/test/counterfactuals \
  -H "Content-Type: application/json" \
  -d '{
    "text": "Test content for revert validation",
    "expected_version": "v1.5.1"
  }'

# Expected: {"meta": {"engine_version": "1.3.0"}, ...}
```

### 8.2 Git Revert Strategy

If feature flags fail, use git revert:

```bash
# Identify v1.6 commits
git log --oneline | grep "v1.6"

# Create revert branch
git checkout -b revert-v1-6 main

# Revert commits in reverse order
git revert <commit-hash-3>
git revert <commit-hash-2>
git revert <commit-hash-1>

# Deploy revert
git push origin revert-v1-6
# Create and merge PR immediately
```

### 8.3 Database Rollback

No database changes required for v1.6 (behavioral only).

---

## 9. Acceptance Criteria

### 9.1 Behavioral Acceptance

| Criterion | Test Method | Target | Pass/Fail |
|-----------|-------------|--------|-----------|
| **Content Anchoring** | % of Tier 1 with quotes | ≥60% | [ ] |
| **Suppression Rate** | Items suppressed vs v1.5.1 | ≥20% | [ ] |
| **Procedure Format** | % of Tier 3 as 3-step | ≥90% | [ ] |
| **Platform Compliance** | Cross-contamination instances | 0 | [ ] |
| **Context Matching** | Appropriate advice rate | ≥85% | [ ] |

### 9.2 Technical Acceptance

| Criterion | Test Method | Target | Pass/Fail |
|-----------|-------------|--------|-----------|
| **Contract Compliance** | JSON schema validation | 100% | [ ] |
| **Determinism** | Identical input test x100 | 100% | [ ] |
| **Response Time** | p95 latency | ≤110% baseline | [ ] |
| **Error Rate** | 4xx/5xx responses | ≤baseline | [ ] |
| **Memory Usage** | Peak memory | ≤110% baseline | [ ] |

### 9.3 Safety Acceptance

| Criterion | Test Method | Target | Pass/Fail |
|-----------|-------------|--------|-----------|
| **Feature Flag** | Toggle test | Instant | [ ] |
| **Revert Time** | Full revert drill | <2 min | [ ] |
| **Audit Logging** | Log completeness | 100% | [ ] |
| **Circuit Breaker** | Trigger test | Working | [ ] |

### 9.4 User Experience Acceptance

Run A/B test with 5% traffic for 48 hours:

| Metric | Measurement | Success Criteria |
|--------|-------------|-----------------|
| **Relevance Score** | User survey (1-5) | ≥baseline |
| **Specificity Rating** | Automated scoring | >baseline +15% |
| **Engagement Rate** | Click-through on advice | ≥baseline |
| **Complaint Rate** | User reports | ≤baseline |

---

## Implementation Checklist

### Pre-Development
- [ ] Review strategic plan alignment
- [ ] Create feature branch `feature/v1-6-behavioral-evolution`
- [ ] Set up local feature flags
- [ ] Create test data sets

### Development Phase 1: Infrastructure (Days 1-2)
- [ ] Implement `ContentAnalyzer` module
- [ ] Implement `SuppressionEngine` module
- [ ] Implement `PlatformVocabulary` module
- [ ] Add feature flag configuration
- [ ] Add audit logging framework

### Development Phase 2: Tier Modifications (Days 3-4)
- [ ] Modify Tier 1 selection logic
- [ ] Add content anchoring to Tier 1
- [ ] Modify Tier 2 context matching
- [ ] Add suppression matrix to Tier 2
- [ ] Convert Tier 3 to procedure format
- [ ] Add safe experiment validation

### Development Phase 3: Integration (Days 5-6)
- [ ] Integrate suppression engine
- [ ] Add platform vocabulary quarantine
- [ ] Update sanitizer integration
- [ ] Add determinism guarantees
- [ ] Implement circuit breaker

### Testing Phase (Days 7-9)
- [ ] Unit tests for new modules
- [ ] Integration tests for tiers
- [ ] Contract compliance tests
- [ ] Determinism validation tests
- [ ] Performance benchmarks
- [ ] Revert procedure drill

### Staging Deployment (Days 10-11)
- [ ] Deploy to staging environment
- [ ] Run full test suite on staging
- [ ] Manual QA testing
- [ ] Load testing
- [ ] Rollback testing

### Production Rollout (Days 12-14)
- [ ] Deploy with flags disabled
- [ ] Enable for internal testing (0.1%)
- [ ] Enable for 5% of traffic
- [ ] Monitor metrics for 48 hours
- [ ] Decision gate for 25% rollout
- [ ] Decision gate for 100% rollout

### Post-Rollout (Days 15-16)
- [ ] Analyze audit logs
- [ ] Calculate success metrics
- [ ] Document learnings
- [ ] Plan v1.7 improvements

---

## Risk Register

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| **Over-suppression** | Medium | High | Conservative thresholds initially |
| **Performance regression** | Low | High | Circuit breaker + monitoring |
| **Content analysis errors** | Medium | Medium | Fallback to v1.5.1 logic |
| **Platform confusion** | Low | Medium | Strict vocabulary quarantine |
| **Rollback failure** | Very Low | Critical | Multiple revert mechanisms |

---

## Success Metrics Summary

**30-Day Post-Rollout Targets**:
- Content Anchoring Rate: ≥60%
- Suppression Effectiveness: ≥20% reduction in noise
- Procedure Quality: ≥90% actionable format
- User Satisfaction: ≥baseline (no regression)
- System Stability: 99.9% uptime maintained
- Zero Contract Breaks: 100% compatibility

---

## Approval Gates

### Engineering Sign-off Required
- [ ] Senior Backend Engineer
- [ ] QA Lead
- [ ] DevOps Lead
- [ ] Product Owner

### Go-Live Criteria
- [ ] All acceptance criteria met
- [ ] Staging validation complete
- [ ] Rollback tested successfully
- [ ] Team confidence HIGH
- [ ] No blocking issues

---

**Next Steps**:
1. Engineering team review of this plan
2. Clarification of any implementation details
3. Resource allocation and sprint planning
4. Development kickoff

**Authority**: Tactical Command
**Status**: Ready for Engineering Review
**Estimated Timeline**: 16 days from approval to full rollout

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
