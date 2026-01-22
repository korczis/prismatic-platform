#!/usr/bin/env elixir
# Test script to compare current JWT response with Golden standard

# Golden standard structure (from RTF file)
golden = %{
  "meta" => %{
    "deterministic" => true,
    "timestamp" => "2026-01-14T13:22:38.784454Z",
    "warnings" => [
      %{
        "code" => "low_confidence",
        "message" => "Analysis confidence is below threshold",
        "details" => %{
          "threshold" => 0.5,
          "confidence" => 0.346
        }
      }
    ],
    "request_id" => "e35fde49-cd76-48a4-b32e-1420fd20d8c7",
    "input_type" => "text",
    "processing_time_ms" => 5,
    "deterministic_seed" => 2_108_774_681,
    "vision" => %{
      "status" => "skipped",
      "confidence" => nil,
      "provider" => nil,
      "duration_ms" => nil
    },
    "engine_version" => "1.3.0",
    "vision_analyzed" => false,
    "counterfactuals_total" => 5
  },
  "analysis_traits" => %{
    "status" => "complete",
    "method" => "direct_trait_scoring",
    "insights" => [
      "MODERATE viral potential - content has good shareability factors",
      "Interactive elements encourage engagement",
      "Top viral drivers: question formulation, resilience display, problem reframing"
    ],
    "trait_profile" => %{
      "_version" => "1.0.0",
      "conscientiousness" => 0.6,
      "creativity" => 0.5,
      "enthusiasm" => 0.5,
      "openness" => 0.6,
      "social_confidence" => 0.5,
      "warmth" => 0.5,
      "_timestamp" => "2026-01-14T13:22:37.172448Z",
      "achievement_orientation" => 0.5,
      "agreeableness" => 0.5,
      "analytical_thinking" => 0.68,
      "assertiveness" => 0.5,
      "curiosity" => 0.8,
      "empathy" => 0.6,
      "extraversion" => 0.5,
      "leadership" => 0.4,
      "neuroticism" => 0.3,
      "persistence" => 0.5,
      "risk_taking" => 0.4
    },
    "virality_scores" => %{
      "version" => "virality_v1",
      "_version" => "1.0.0",
      "semantics" => %{
        "share_score" =>
          "Content shareability score based on narrative structure and presentation quality",
        "risk_score" =>
          "INVERTED metric: 0.0 = high engagement (low risk), 1.0 = low engagement (high risk), 0.5 = unknown (no engagement traits measured). Does NOT measure content controversy or brand safety.",
        "reach_score" =>
          "Proxy for social amplification capability - measures influence potential, not guaranteed audience reach",
        "comment_score" =>
          "Emotional engagement potential - not all comments are emotionally driven"
      },
      "viral_potential" => 0.51,
      "confidence" => 0.858,
      "subscores" => %{
        "engagement_triggers" => 0.595,
        "content_shareability" => 0.525,
        "emotional_contagion" => 0.471,
        "social_amplification" => 0.5
      },
      "share_score" => 0.525,
      "risk_score" => 0.405,
      "reach_score" => 0.5,
      "limitations" => [
        "Canonical scores are semantic approximations mapped from domain-specific subscores",
        "Risk score uses inverted engagement logic (high engagement = low numeric score)",
        "Modality-based scoring depends on psychological trait detection accuracy",
        "Zero scores indicate measured absence of trait expression, not missing measurement data"
      ],
      "dominant_category" => "engagement_triggers",
      "comment_score" => 0.471,
      "active_modalities" => 25,
      "modality_scores" => %{
        "emotional_contagion" => 0.3,
        "alternative_consideration" => 0.6,
        "competition_engagement" => 0.5,
        "confidence_expression" => 0.5,
        "creative_risk_taking" => 0.4,
        "emotional_authenticity" => 0.6,
        "energy_display" => 0.5,
        "expertise_demonstration" => 0.6,
        "group_contribution" => 0.5,
        "humor" => 0.54,
        "influence_tactics" => 0.5,
        "joy_expression" => 0.5,
        "metaphor_usage" => 0.5,
        "original_ideas" => 0.5,
        "problem_reframing" => 0.68,
        "question_formulation" => 0.8,
        "recognition_seeking" => 0.5,
        "resilience_display" => 0.7,
        "risk_assessment" => 0.6,
        "social_initiation" => 0.5,
        "storytelling" => 0.5,
        "stress_expression" => 0.3,
        "success_celebration" => 0.5,
        "surprise_reactions" => 0.48,
        "teaching_approach" => 0.4,
        "trust_building" => 0.5,
        "wisdom_expression" => 0.68
      },
      "weights_applied" => %{
        "engagement_triggers" => 0.15,
        "content_shareability" => 0.25,
        "emotional_contagion" => 0.35,
        "social_amplification" => 0.25
      }
    }
  }
}

IO.puts("=== GOLDEN STANDARD STRUCTURE ===")
IO.puts("analysis_traits keys: #{inspect(Map.keys(golden["analysis_traits"]))}")

IO.puts(
  "virality_scores keys: #{inspect(Map.keys(golden["analysis_traits"]["virality_scores"]))}"
)

IO.puts(
  "\nvirality_scores.subscores: #{inspect(golden["analysis_traits"]["virality_scores"]["subscores"])}"
)

IO.puts(
  "\nvirality_scores.modality_scores count: #{map_size(golden["analysis_traits"]["virality_scores"]["modality_scores"])}"
)

# Now let's trace where the current response differs
IO.puts("\n=== DIAGNOSING CURRENT IMPLEMENTATION ===")

# Load the ResponseFormatter module path
formatter_path =
  "/Users/linhnguyen/dev/prismatic-platform/sparkline/lib/sparkline/analysis/response_formatter.ex"

IO.puts("Checking ResponseFormatter at: #{formatter_path}")

# Key findings from code inspection:
IO.puts("""

KEY FINDINGS FROM CODE INSPECTION:

1. ResponseFormatter.extract_analysis_traits (line 503-570):
   - Returns DIFFERENT structure than Golden
   - Current: {content_type, trait_detection_reliability, virality_scores: {viral_potential, engagement_prediction, shareability_index}}
   - Golden: {status, method, insights, trait_profile, virality_scores: FULL STRUCTURE}

2. Virality scores mapping ISSUES:
   - Current only extracts 3 fields (viral_potential, engagement_prediction, shareability_index)
   - Golden has 15+ fields including subscores, modality_scores, semantics, etc.

3. Extensions nesting BUG:
   - Line 65: extensions: %{} created at top level
   - AnalysisJSON line 186: Creates another extensions with excess fields
   - Result: extensions.extensions nesting

4. Missing trait_profile in current:
   - Golden has full trait_profile with all personality scores
   - Current implementation drops this entirely

REQUIRED FIXES:
1. Restore Golden analysis_traits structure
2. Restore full virality_scores with all subscores and modality_scores
3. Fix extensions double-nesting
4. Preserve trait_profile data
""")
