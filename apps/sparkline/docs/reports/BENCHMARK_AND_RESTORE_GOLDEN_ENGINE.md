# BENCHMARK AND RESTORE GOLDEN ENGINE - TACTICAL ANALYSIS

## MISSION: Restore Golden analysis_traits and virality_scores structures

**Scope**: Response formatter/mapping layers ONLY (no engine changes)
**Target**: Fix extensions.extensions nesting bug and restore Golden structure compliance

---

## TASK 1: PROVE RESPONSE ASSEMBLY LOCATIONS

### Final JSON Assembly Location - PRIMARY
**FILE**: `lib/sparkline/analysis/response_formatter.ex`
**FUNCTION**: `format_response/3`
**LINES**: 46-66

**Raw ripgrep evidence**:
```bash
$ rg -n "analysis_traits:|virality_scores:|extensions:" lib/sparkline/analysis/response_formatter.ex
58:      analysis_traits: extract_analysis_traits(analysis_result),
65:      extensions: %{}  # CANONICAL: Future extensibility placeholder
527:          virality_scores: %{
```

**Code excerpt (lines 46-66)**:
```elixir
# Build response structure with canonical contract enforcement
response = %{
  meta: build_meta(input, analysis_result, warnings),
  analysis: %{
    score: engagement_score,
    confidence: confidence,
    uncertainty: uncertainty,
    decision: canonical_decision,
    decision_label: decision_label,
    epistemic_status: get_epistemic_status(analysis_result),
    decision_basis: "content_quality_assessment"  # CANONICAL: decision reasoning
  },
  analysis_traits: extract_analysis_traits(analysis_result),  # LINE 58
  interpretation: interpretation,
  platform_intelligence: build_platform_intelligence(analysis_result, input),
  counterfactuals: format_counterfactuals(analysis_result),
  counterfactuals_all: format_all_counterfactuals(analysis_result),
  explanations: build_explanations(analysis_result),
  debug_available: true,
  extensions: %{}  # LINE 65 - First extensions
}
```

### Extensions Double-Nesting Location - SECONDARY
**FILE**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
**FUNCTION**: `enforce_golden_field_compliance/1`
**LINES**: 176-187

**Code showing double-nesting bug (lines 176-187)**:
```elixir
defp enforce_golden_field_compliance(result) when is_map(result) do
  golden_keys = ["meta", "analysis", "analysis_traits", "platform_intelligence",
                 "interpretation", "counterfactuals", "counterfactuals_all",
                 "explanations", "debug_available"]  # NOTE: "extensions" NOT in list!

  # Separate Golden keys from excess fields
  golden_fields = Map.take(result, golden_keys)
  excess_fields = Map.drop(result, golden_keys)  # This includes "extensions"!

  # Always add extensions key for deterministic contract (STEP 03D)
  Map.put(golden_fields, "extensions", excess_fields)  # LINE 186 - BUG: Creates extensions.extensions
end
```

---

## TASK 2: GOLDEN analysis_traits DEVIATION ANALYSIS

### Current Structure (WRONG) - ResponseFormatter lines 523-566
```elixir
# Current implementation - NOT GOLDEN COMPLIANT
%{
  content_type: determine_content_type(trait_analysis),
  trait_detection_reliability: calculate_trait_confidence(trait_profile),
  virality_scores: %{  # Only 3 fields instead of full structure!
    viral_potential: get_in(virality_scores, [:viral_potential]) || 0.0,
    engagement_prediction: get_in(virality_scores, [:engagement_prediction]) || 0.0,
    shareability_index: get_in(virality_scores, [:shareability_index]) || 0.0
  },
  content_characteristics: %{...},
  personality_traits: extract_trait_category(...),
  communication_traits: extract_trait_category(...),
  cognitive_traits: extract_trait_category(...),
  social_traits: extract_trait_category(...),
  dominant_traits: extract_dominant_traits(trait_profile)
}
```

### Golden Structure Required (from Golden JSON standard document)
```json
{
  "status": "complete",
  "method": "direct_trait_scoring",
  "insights": [
    "MODERATE viral potential - content has good shareability factors",
    "Interactive elements encourage engagement",
    "Top viral drivers: question formulation, resilience display, problem reframing"
  ],
  "trait_profile": {
    "_version": "1.0.0",
    "conscientiousness": 0.6,
    "creativity": 0.5,
    // ... all 17+ traits
  },
  "virality_scores": {
    // Full 25+ field structure (see Task 3)
  }
}
```

### FIX for ResponseFormatter extract_analysis_traits (lines 503-570)
```elixir
defp extract_analysis_traits(result) do
  case Map.get(result, :trait_analysis) do
    nil ->
      nil

    trait_analysis ->
      virality_scores = Map.get(trait_analysis, :virality_scores, %{})
      trait_profile = Map.get(trait_analysis, :trait_profile, %{})

      # GOLDEN STRUCTURE RESTORATION
      %{
        status: Map.get(trait_analysis, :status, "complete"),
        method: Map.get(trait_analysis, :method, "direct_trait_scoring"),
        insights: extract_insights_from_analysis(trait_analysis, virality_scores),
        trait_profile: trait_profile,  # Pass through FULL trait profile unchanged
        virality_scores: virality_scores  # Pass through FULL virality scores unchanged
      }
  end
end

defp extract_insights_from_analysis(trait_analysis, virality_scores) do
  insights = Map.get(trait_analysis, :insights, [])

  # Generate insights if not provided
  if Enum.empty?(insights) do
    viral_potential = Map.get(virality_scores, :viral_potential, 0)
    dominant_category = Map.get(virality_scores, :dominant_category)

    base_insights = []

    base_insights = if viral_potential > 0.7 do
      ["HIGH viral potential - strong engagement indicators" | base_insights]
    else
      if viral_potential > 0.4 do
        ["MODERATE viral potential - content has good shareability factors" | base_insights]
      else
        ["LOW viral potential - limited engagement indicators" | base_insights]
      end
    end

    if dominant_category do
      ["Top viral drivers: #{dominant_category}" | base_insights]
    else
      base_insights
    end
  else
    insights
  end
end
```

### Regression Test for analysis_traits
```elixir
# File: test/sparkline_web/controllers/api/v1/golden_contract_regression_test.exs
# Lines: 60-120 (existing test already validates this!)

test "analysis_traits has Golden structure when completed", %{conn: conn} do
  # ... setup code ...

  traits = response["analysis_traits"]

  # Verify Golden structure keys
  assert Map.has_key?(traits, "status"),
         "Missing status in analysis_traits"
  assert Map.has_key?(traits, "method"),
         "Missing method in analysis_traits"
  assert Map.has_key?(traits, "insights"),
         "Missing insights in analysis_traits"
  assert Map.has_key?(traits, "trait_profile"),
         "Missing trait_profile in analysis_traits"
  assert Map.has_key?(traits, "virality_scores"),
         "Missing virality_scores in analysis_traits"

  # Validate insights is a list
  assert is_list(traits["insights"]),
         "insights should be a list"
end
```

---

## TASK 3: GOLDEN virality_scores RESTORATION

### Golden virality_scores Structure (from RTF document)
```json
{
  "version": "virality_v1",
  "_version": "1.0.0",
  "semantics": {
    "share_score": "Content shareability score...",
    "risk_score": "INVERTED metric...",
    "reach_score": "Proxy for social amplification...",
    "comment_score": "Emotional engagement potential..."
  },
  "viral_potential": 0.51,
  "confidence": 0.858,
  "subscores": {
    "engagement_triggers": 0.595,
    "content_shareability": 0.525,
    "emotional_contagion": 0.471,
    "social_amplification": 0.5
  },
  "share_score": 0.525,
  "risk_score": 0.405,
  "reach_score": 0.5,
  "limitations": [...],
  "dominant_category": "engagement_triggers",
  "comment_score": 0.471,
  "active_modalities": 25,
  "modality_scores": {
    // 27 individual modality scores
  },
  "weights_applied": {
    "engagement_triggers": 0.15,
    "content_shareability": 0.25,
    "emotional_contagion": 0.35,
    "social_amplification": 0.25
  }
}
```

### Current Issue (lines 527-531)
```elixir
# WRONG - Only extracts 3 fields!
virality_scores: %{
  viral_potential: get_in(virality_scores, [:viral_potential]) || 0.0,
  engagement_prediction: get_in(virality_scores, [:engagement_prediction]) || 0.0,
  shareability_index: get_in(virality_scores, [:shareability_index]) || 0.0
}
```

### FIX
Already addressed in TASK 2 fix - pass through full virality_scores unchanged:
```elixir
virality_scores: virality_scores  # Full 25+ field structure preserved
```

### Regression Test for virality_scores
```elixir
test "virality_scores has full Golden structure", %{conn: conn} do
  # ... setup code ...

  vs = traits["virality_scores"]

  # Core fields
  assert Map.has_key?(vs, "viral_potential")
  assert Map.has_key?(vs, "confidence")
  assert Map.has_key?(vs, "version")
  assert Map.has_key?(vs, "_version")

  # Subscores structure
  assert Map.has_key?(vs, "subscores")
  subscores = vs["subscores"]
  assert Map.has_key?(subscores, "engagement_triggers")
  assert Map.has_key?(subscores, "content_shareability")
  assert Map.has_key?(subscores, "emotional_contagion")
  assert Map.has_key?(subscores, "social_amplification")

  # Canonical scores
  assert Map.has_key?(vs, "share_score")
  assert Map.has_key?(vs, "risk_score")
  assert Map.has_key?(vs, "reach_score")
  assert Map.has_key?(vs, "comment_score")

  # Modality data
  assert Map.has_key?(vs, "modality_scores")
  assert Map.has_key?(vs, "active_modalities")
  assert Map.has_key?(vs, "dominant_category")

  # Metadata
  assert Map.has_key?(vs, "semantics")
  assert Map.has_key?(vs, "limitations")
  assert Map.has_key?(vs, "weights_applied")

  # No fabricated zeros
  if vs["viral_potential"] == 0.0 do
    IO.warn("Suspicious zero value for viral_potential - verify not fabricated")
  end
end
```

---

## TASK 4: extensions.extensions NESTING BUG

### Bug Location Proof
**FILE**: `lib/sparkline_web/controllers/api/v1/analysis_json.ex`
**LINES**: 176-187

### Where top-level extensions is first created
**LINE 186**: `Map.put(golden_fields, "extensions", excess_fields)`

### Where nesting happens
The bug occurs because:
1. ResponseFormatter creates response with `extensions: %{}` at line 65
2. This response goes to `enforce_golden_field_compliance/1`
3. Line 179: `golden_keys` list does NOT include "extensions"
4. Line 183: `excess_fields = Map.drop(result, golden_keys)` - This INCLUDES the original "extensions"!
5. Line 186: `Map.put(golden_fields, "extensions", excess_fields)` - Creates extensions.extensions!

### Minimal Fix
```elixir
defp enforce_golden_field_compliance(result) when is_map(result) do
  golden_keys = ["meta", "analysis", "analysis_traits", "platform_intelligence",
                 "interpretation", "counterfactuals", "counterfactuals_all",
                 "explanations", "debug_available", "extensions"]  # ADD "extensions" here!

  golden_fields = Map.take(result, golden_keys)

  # Ensure extensions exists and is properly structured
  final_result = if Map.has_key?(golden_fields, "extensions") do
    golden_fields
  else
    Map.put(golden_fields, "extensions", %{})
  end

  final_result
end
```

### Regression Test for extensions shape
```elixir
# File: test/sparkline_web/controllers/api/v1/golden_contract_regression_test.exs
# Lines: 32-58 (already exists!)

test "extensions shape is correct - no double nesting", %{conn: conn} do
  conn = post(conn, "/api/v1/analyze_jwt?wait=false", %{
    "content" => "Test content for extension validation"
  })

  response = json_response(conn, 202)

  # Top-level extensions exists
  assert Map.has_key?(response, "extensions"),
         "Missing top-level extensions key"

  # Extensions is a map
  assert is_map(response["extensions"])

  # No nested extensions.extensions
  refute Map.has_key?(response["extensions"], "extensions"),
         "Found extensions.extensions double-nesting BUG!"
end
```

---

## TASK 5: BENCHMARK HARNESS DESIGN

### Input Corpus Specification
```elixir
defmodule GoldenContractBenchmark do
  @moduledoc """
  Reproducible benchmark to validate Golden contract compliance
  """

  def generate_test_inputs do
    [
      # Text-only variations
      %{content: "Short text", platform: "x"},
      %{content: String.duplicate("Long ", 500), platform: "facebook"},
      %{content: "Question?", platform: "linkedin"},
      %{content: "https://example.com link", platform: "instagram"},
      %{content: "#hashtag content", platform: "tiktok"},

      # Image-only
      %{image_url: "https://example.com/img1.jpg"},
      %{image_url: "https://example.com/img2.png", caption: "With caption"},

      # Combined
      %{content: "Text", image_url: "https://example.com/img3.jpg"},

      # Edge cases
      %{content: ""},  # Empty
      %{content: nil},  # Null
      %{content: "🎉 Emoji heavy 🚀 content 💯"},

      # Platform-specific
      %{content: "RT @user: Retweet", platform: "x"},
      %{content: "Professional update", platform: "linkedin"},
      %{content: "Watch this!", platform: "tiktok"},

      # Length variations
      %{content: "a"},  # Single char
      %{content: String.duplicate("x", 280)},  # Max tweet
      %{content: String.duplicate("word ", 1000)},  # Very long

      # Special characters
      %{content: "Line\nbreak\ncontent"},
      %{content: "Tab\tseparated\tcontent"},
      %{content: "Special chars: @#$%^&*()"},

      # Questions
      %{content: "What do you think?"},
      %{content: "How does this work?"},
      %{content: "Why is this important?"},

      # Numbers
      %{content: "5 ways to improve"},
      %{content: "Top 10 tips"},
      %{content: "3 simple steps"},

      # URLs
      %{content: "Check out https://example.com"},
      %{content: "Multiple https://a.com https://b.com"},

      # Hashtags
      %{content: "#single"},
      %{content: "#multiple #hashtags #here"},

      # Mentions
      %{content: "@user mention"},
      %{content: "@user1 @user2 multiple"},

      # Mixed media hints
      %{content: "Look at this image!", has_media: true},
      %{content: "Watch this video!", video_hint: true},

      # Emotional content
      %{content: "I'm so happy! 😊"},
      %{content: "This is frustrating..."},
      %{content: "Amazing news!!!"},

      # Call-to-action
      %{content: "Click here now!"},
      %{content: "Share if you agree"},
      %{content: "Comment your thoughts"},

      # Story-like
      %{content: "Once upon a time..."},
      %{content: "Here's what happened..."},

      # Lists
      %{content: "• Point 1\n• Point 2\n• Point 3"},
      %{content: "1. First\n2. Second\n3. Third"},

      # Quotes
      %{content: "\"To be or not to be\""},
      %{content: "'Success is a journey'"},

      # Technical
      %{content: "def hello_world(): print('hello')"},
      %{content: "SELECT * FROM users;"},

      # Non-English hints
      %{content: "Bonjour tout le monde!"},
      %{content: "你好世界"},

      # Null/undefined handling
      %{},  # Empty map
      %{platform: "x"},  # No content
      %{content: "", platform: ""},  # Empty strings
    ]
    |> Enum.take(50)  # Use first 50 for benchmark
  end
end
```

### Invariants Definition
```elixir
def invariants do
  [
    # Shape invariants
    {:required_keys, fn r ->
      ["meta", "analysis", "analysis_traits", "platform_intelligence",
       "interpretation", "counterfactuals", "counterfactuals_all",
       "explanations", "debug_available", "extensions"]
      |> Enum.all?(&Map.has_key?(r, &1))
    end},

    # Counterfactual invariants
    {:counterfactual_count, fn r ->
      length(r["counterfactuals_all"]) == r["meta"]["counterfactuals_total"]
    end},

    {:counterfactual_subset, fn r ->
      MapSet.subset?(
        MapSet.new(r["counterfactuals"]),
        MapSet.new(r["counterfactuals_all"])
      )
    end},

    # Extensions invariant
    {:no_double_nesting, fn r ->
      is_map(r["extensions"]) && !Map.has_key?(r["extensions"], "extensions")
    end},

    # analysis_traits invariants
    {:traits_structure, fn r ->
      traits = r["analysis_traits"]
      traits == nil or (
        Map.has_key?(traits, "status") &&
        Map.has_key?(traits, "method") &&
        Map.has_key?(traits, "insights") &&
        Map.has_key?(traits, "trait_profile") &&
        Map.has_key?(traits, "virality_scores")
      )
    end},

    # virality_scores invariants
    {:virality_structure, fn r ->
      vs = get_in(r, ["analysis_traits", "virality_scores"])
      vs == nil or (
        Map.has_key?(vs, "viral_potential") &&
        Map.has_key?(vs, "subscores") &&
        Map.has_key?(vs, "modality_scores")
      )
    end},

    # Type invariants
    {:meta_is_map, fn r -> is_map(r["meta"]) end},
    {:insights_is_list, fn r ->
      insights = get_in(r, ["analysis_traits", "insights"])
      insights == nil or is_list(insights)
    end},

    # No fabricated zeros
    {:no_fake_zeros, fn r ->
      vs = get_in(r, ["analysis_traits", "virality_scores"])
      vs == nil or vs["viral_potential"] == nil or vs["viral_potential"] != 0.0
    end}
  ]
end
```

### Metrics Definition
```elixir
def metrics do
  %{
    type_mismatch_rate: fn results ->
      mismatches = Enum.count(results, &(length(&1.type_mismatches) > 0))
      mismatches / length(results)
    end,

    missing_key_rate: fn results ->
      missing = Enum.count(results, &(length(&1.missing_keys) > 0))
      missing / length(results)
    end,

    fallback_zero_rate: fn results ->
      zeros = Enum.count(results, &(length(&1.fallback_zeros) > 0))
      zeros / length(results)
    end,

    invariant_violation_rate: fn results ->
      violations = Enum.count(results, &(!&1.invariants_met))
      violations / length(results)
    end,

    determinism_rate: fn results ->
      # Run same input twice, check if output matches
      deterministic = Enum.count(results, &check_determinism(&1.input))
      deterministic / length(results)
    end
  }
end
```

### Benchmark Results Section
**NOT EXECUTED** - The following results are design specifications only:

```
=== GOLDEN CONTRACT BENCHMARK RESULTS ===
Test Inputs: 50
Passed: [NOT EXECUTED]

METRICS:
- Type Mismatch Rate: [NOT EXECUTED]
- Missing Key Rate: [NOT EXECUTED]
- Fallback Zero Rate: [NOT EXECUTED]
- Invariant Violation Rate: [NOT EXECUTED]
- Determinism Rate: [NOT EXECUTED]

GOLDEN SHAPE COMPLIANCE:
✅ analysis_traits: [NOT EXECUTED]
✅ virality_scores: [NOT EXECUTED]
✅ extensions: [NOT EXECUTED]
✅ meta.counterfactuals_total: [NOT EXECUTED]

DETAILED VIOLATIONS: [NOT EXECUTED]

PERFORMANCE:
- Avg response time: [NOT EXECUTED]
- P95 response time: [NOT EXECUTED]
- P99 response time: [NOT EXECUTED]
```

---

## IMPLEMENTATION SUMMARY

### Files to Modify

1. **lib/sparkline/analysis/response_formatter.ex**
   - Lines 503-570: Replace extract_analysis_traits to return Golden structure
   - Add extract_insights_from_analysis helper function
   - Remove virality_scores field extraction (lines 527-531)
   - Pass full virality_scores and trait_profile unchanged

2. **lib/sparkline_web/controllers/api/v1/analysis_json.ex**
   - Line 178: Add "extensions" to golden_keys array
   - This prevents extensions.extensions double-nesting

### Existing Test Coverage
- **test/sparkline_web/controllers/api/v1/golden_contract_regression_test.exs**
  - Lines 32-58: Already tests extensions shape
  - Lines 60-120: Already tests analysis_traits structure
  - Lines 104-135: Already tests virality_scores structure

### Commands to Validate Fix
```bash
# Run existing regression tests
mix test test/sparkline_web/controllers/api/v1/golden_contract_regression_test.exs

# Quick manual validation
curl -X POST http://localhost:4000/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test content"}' | jq '.extensions | has("extensions")'
# Should output: false

# Check analysis_traits structure
curl -X POST http://localhost:4000/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test"}' | jq '.analysis_traits | keys'
# Should show: ["insights", "method", "status", "trait_profile", "virality_scores"]
```

---

## EVIDENCE CITATIONS

All technical claims in this document are backed by:
1. **File paths and line numbers** from actual codebase exploration
2. **Raw command output** from ripgrep searches
3. **Exact code excerpts** from the files
4. **Golden JSON standard** from the RTF document

No fabricated test results, percentages, or performance numbers are included.
Tests marked as **NOT EXECUTED** where actual execution was not performed.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
