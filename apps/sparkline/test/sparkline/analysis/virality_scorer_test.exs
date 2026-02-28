defmodule Sparkline.Analysis.ViralityScorerTest do
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.ViralityScorer

  describe "score/1" do
    test "returns complete virality analysis structure" do
      # Simulate modality expressions with atom keys (pre-normalized for testing)
      # In production, these would come from PrismaticModalities.Manager
      modality_expressions = %{
        emotional_contagion: 0.8,
        influence_tactics: 0.6,
        storytelling: 0.7
      }

      result = ViralityScorer.score(modality_expressions)

      assert Map.has_key?(result, :viral_potential)
      assert Map.has_key?(result, :subscores)
      assert Map.has_key?(result, :modality_scores)
      assert Map.has_key?(result, :active_modalities)
      assert Map.has_key?(result, :dominant_category)
      assert Map.has_key?(result, :weights_applied)
      assert Map.has_key?(result, :confidence)

      # Check subscores structure
      assert Map.has_key?(result.subscores, :emotional_contagion)
      assert Map.has_key?(result.subscores, :social_amplification)
      assert Map.has_key?(result.subscores, :content_shareability)
      assert Map.has_key?(result.subscores, :engagement_triggers)
    end

    test "normalizes atom keys correctly for testing" do
      modality_expressions = %{
        humor: 0.9
      }

      result = ViralityScorer.score(modality_expressions)

      assert Map.has_key?(result.modality_scores, :humor)
      assert result.modality_scores.humor == 0.9
    end

    test "filters out invalid keys gracefully" do
      modality_expressions = %{
        "string_key" => 0.8,
        joy_expression: 0.7
      }

      result = ViralityScorer.score(modality_expressions)

      assert Map.has_key?(result.modality_scores, :joy_expression)
      refute Map.has_key?(result.modality_scores, "string_key")
      assert map_size(result.modality_scores) == 1
    end

    test "calculates emotional contagion subscore correctly" do
      modality_expressions = %{
        emotional_contagion: 0.8,
        joy_expression: 0.6
      }

      result = ViralityScorer.score(modality_expressions)

      # Emotional contagion should be weighted average
      # With direct atom keys, scoring is different
      # Category score is average of modality scores in that category
      assert is_float(result.subscores.emotional_contagion)
      assert result.subscores.emotional_contagion > 0
    end

    test "identifies dominant category correctly" do
      # High emotional, low others
      emotional_expressions = %{
        emotional_contagion: 0.9,
        emotional_authenticity: 0.85
      }

      result = ViralityScorer.score(emotional_expressions)
      assert result.dominant_category == :emotional_contagion

      # High social, low others
      social_expressions = %{
        influence_tactics: 0.95,
        social_initiation: 0.8
      }

      result = ViralityScorer.score(social_expressions)
      assert result.dominant_category == :social_amplification
    end

    test "counts active modalities correctly" do
      modality_expressions = %{
        # Above 0.3 threshold
        joy_expression: 0.5,
        # Below 0.3 threshold
        stress_expression: 0.2,
        # Above 0.3 threshold
        humor: 0.7
      }

      result = ViralityScorer.score(modality_expressions)
      assert result.active_modalities == 2
    end

    test "handles empty modality expressions" do
      result = ViralityScorer.score(%{})

      assert result.viral_potential == 0.0
      assert result.active_modalities == 0
      assert result.confidence == 0.0
      assert Enum.all?(Map.values(result.subscores), &(&1 == 0.0))
    end

    test "adaptive weighting when categories are missing" do
      # Only emotional modalities
      emotional_only = %{
        emotional_contagion: 0.8
      }

      result = ViralityScorer.score(emotional_only)

      # Should reweight to give full weight to emotional
      assert result.weights_applied.emotional_contagion == 1.0
      assert result.weights_applied.social_amplification == 0.0
    end

    test "viral potential respects category weights" do
      # High weight category
      high_weight = %{
        emotional_contagion: 0.5
      }

      # Lower weight category
      low_weight = %{
        stress_expression: 0.5
      }

      high_result = ViralityScorer.score(high_weight)
      low_result = ViralityScorer.score(low_weight)

      # Emotional contagion should produce higher viral potential
      assert high_result.viral_potential > low_result.viral_potential
    end

    test "confidence calculation reflects modality strength" do
      weak_expressions = %{
        joy_expression: 0.2
      }

      strong_expressions = %{
        joy_expression: 0.9,
        humor: 0.8
      }

      weak_result = ViralityScorer.score(weak_expressions)
      strong_result = ViralityScorer.score(strong_expressions)

      assert strong_result.confidence > weak_result.confidence
    end
  end

  describe "generate_insights/1" do
    test "generates appropriate insights for high viral potential" do
      virality_result = %{
        viral_potential: 0.8,
        dominant_category: :emotional_contagion,
        subscores: %{
          emotional_contagion: 0.85,
          social_amplification: 0.7,
          content_shareability: 0.6,
          engagement_triggers: 0.5
        },
        modality_scores: %{
          emotional_contagion: 0.9,
          humor: 0.7,
          storytelling: 0.6
        }
      }

      insights = ViralityScorer.generate_insights(virality_result)

      assert Enum.any?(insights, &String.contains?(&1, "HIGH viral potential"))
      assert Enum.any?(insights, &String.contains?(&1, "Emotional resonance"))
    end

    test "identifies weak categories" do
      virality_result = %{
        viral_potential: 0.4,
        dominant_category: :emotional_contagion,
        subscores: %{
          emotional_contagion: 0.6,
          # Weak
          social_amplification: 0.2,
          # Weak
          content_shareability: 0.25,
          engagement_triggers: 0.5
        },
        modality_scores: %{}
      }

      insights = ViralityScorer.generate_insights(virality_result)

      assert Enum.any?(insights, &String.contains?(&1, "Improvement opportunities"))
      assert Enum.any?(insights, &String.contains?(&1, "Social Amplification"))
    end

    test "highlights top modalities" do
      virality_result = %{
        viral_potential: 0.7,
        dominant_category: :content_shareability,
        subscores: %{
          emotional_contagion: 0.5,
          social_amplification: 0.5,
          content_shareability: 0.8,
          engagement_triggers: 0.5
        },
        modality_scores: %{
          storytelling: 0.9,
          humor: 0.85,
          metaphor_usage: 0.7,
          emotional_contagion: 0.3
        }
      }

      insights = ViralityScorer.generate_insights(virality_result)

      assert Enum.any?(insights, &String.contains?(&1, "Top viral drivers"))
      assert Enum.any?(insights, &String.contains?(&1, "storytelling"))
    end
  end

  describe "weighted average regression tests" do
    test "reweights only present modalities - exact numerical assertion" do
      # Test the specific bug: weighted average should only include weights for present modalities
      partial_modalities = %{
        # Only one modality present
        storytelling: 0.6
      }

      result = ViralityScorer.score(partial_modalities)

      # With the fix, content_shareability should be 0.6 (not artificially low)
      # Before fix: 0.6 * 0.6 / (0.6 + 0.4 + 0.5) = 0.24 (wrong)
      # After fix: 0.6 * 0.6 / 0.6 = 0.6 (correct)
      assert result.subscores.content_shareability == 0.6
      assert result.share_score == 0.6
    end

    test "coverage=0 results in nil score and confidence=0.0" do
      # Test when no modalities are present
      empty_modalities = %{}

      result = ViralityScorer.score(empty_modalities)

      # All subscores should be 0.0 when no modalities are present
      assert result.subscores.emotional_contagion == 0.0
      assert result.subscores.social_amplification == 0.0
      assert result.subscores.content_shareability == 0.0
      assert result.subscores.engagement_triggers == 0.0

      # Confidence should be low when no modalities
      assert result.confidence < 0.3
    end

    test "weighted average math correctness with mixed modalities" do
      # Test mixed scenario to verify mathematical correctness
      modalities = %{
        # emotional category
        emotional_contagion: 0.8,
        # shareability category
        storytelling: 0.6
      }

      result = ViralityScorer.score(modalities)

      # Emotional category should only use emotional_contagion weight
      assert result.subscores.emotional_contagion == 0.8
      assert result.comment_score == 0.8

      # Shareability category should only use storytelling weight
      assert result.subscores.content_shareability == 0.6
      assert result.share_score == 0.6

      # Categories with no modalities should be 0.0
      assert result.subscores.social_amplification == 0.0
      assert result.reach_score == 0.0
    end

    # SEMANTIC CORRECTNESS TESTS
    test "includes weights for present modalities even when score is 0.0" do
      # Case A: Mixed Present Modalities (0.0 + 1.0)
      # When a modality is present with 0.0, it should still contribute to weight normalization
      modalities = %{
        # Present but scored zero
        emotional_contagion: 0.0,
        # Present and scored high
        storytelling: 1.0
      }

      result = ViralityScorer.score(modalities)

      # Emotional category: only emotional_contagion present
      # Score: 0.0 * 1.0 / 1.0 = 0.0
      assert result.subscores.emotional_contagion == 0.0
      assert result.comment_score == 0.0

      # Content shareability category: only storytelling present
      # Score: 1.0 * 0.6 / 0.6 = 1.0
      assert result.subscores.content_shareability == 1.0
      assert result.share_score == 1.0

      # Test with multiple modalities in same category
      modalities_multi = %{
        # Present but zero
        storytelling: 0.0,
        # Present and scored high
        humor: 1.0
      }

      result_multi = ViralityScorer.score(modalities_multi)

      # Both modalities are in content_shareability category
      # Weights: storytelling=0.95, humor=0.9
      # Score: (0.0 * 0.95 + 1.0 * 0.9) / (0.95 + 0.9) = 0.486
      assert_in_delta result_multi.subscores.content_shareability, 0.486, 0.01
    end

    test "excludes weights for missing modalities (reweighting)" do
      # Case B: Missing vs Present Zero - crucial semantic distinction
      # When a modality is missing, its weight should NOT be included in denominator

      # Test 1: Only one modality present in category with multiple expected modalities
      modalities = %{
        # Only this modality present (humor and metaphor_usage missing)
        storytelling: 0.8
      }

      result = ViralityScorer.score(modalities)

      # Content shareability category expects: storytelling(0.95), humor(0.9), metaphor_usage(0.8), wisdom_expression(0.75), teaching_approach(0.7)
      # Since only storytelling is present:
      # Score: 0.8 * 0.95 / 0.95 = 0.8 (reweighting excludes missing modalities)
      assert result.subscores.content_shareability == 0.8
      assert result.share_score == 0.8

      # Test 2: Two present, one missing
      modalities_partial = %{
        storytelling: 0.6,
        humor: 0.9
        # metaphor_usage is missing
      }

      result_partial = ViralityScorer.score(modalities_partial)

      # Score: (0.6 * 0.95 + 0.9 * 0.9) / (0.95 + 0.9) = (0.57 + 0.81) / 1.85 = 0.746
      # NOT divided by all weights (0.95 + 0.9 + 0.8 + 0.75 + 0.7) which would be lower
      assert_in_delta result_partial.subscores.content_shareability, 0.746, 0.01
    end

    test "handles all zero scores correctly when all modalities present" do
      # Case C: All Present with Zero - should properly weight even when all are 0.0
      modalities = %{
        # emotional category
        emotional_contagion: 0.0,
        # content_shareability category
        storytelling: 0.0,
        # content_shareability category
        humor: 0.0,
        # content_shareability category
        metaphor_usage: 0.0,
        # social_amplification category
        influence_tactics: 0.0,
        # engagement_triggers category
        recognition_seeking: 0.0
      }

      result = ViralityScorer.score(modalities)

      # All subscores should be 0.0 (properly weighted even though all are zero)
      assert result.subscores.emotional_contagion == 0.0
      assert result.subscores.content_shareability == 0.0
      assert result.subscores.social_amplification == 0.0
      assert result.subscores.engagement_triggers == 0.0

      # Canonical scores should also be 0.0
      assert result.comment_score == 0.0
      assert result.share_score == 0.0
      assert result.reach_score == 0.0
      assert result.risk_score == 0.0

      # But confidence should reflect that modalities were present (not missing)
      # With 6 modalities present: coverage_factor = (6/15) * 0.4 = 0.16
      # Activity and strength are both 0, so total confidence = 0.16
      assert result.confidence > 0.15
    end

    test "zero coverage behavior validation" do
      # Case D: Coverage=0 Behavior Test - no modalities present at all
      empty_modalities = %{}

      result = ViralityScorer.score(empty_modalities)

      # All subscores should be 0.0 when no modalities are present
      assert result.subscores.emotional_contagion == 0.0
      assert result.subscores.social_amplification == 0.0
      assert result.subscores.content_shareability == 0.0
      assert result.subscores.engagement_triggers == 0.0

      # Canonical scores should be 0.0
      assert result.comment_score == 0.0
      assert result.share_score == 0.0
      assert result.reach_score == 0.0
      assert result.risk_score == 0.0

      # Confidence should be very low (no data to base scoring on)
      assert result.confidence < 0.3

      # Viral potential should be 0.0
      assert result.viral_potential == 0.0
    end

    test "semantic distinction: zero score vs missing modality in complex scenario" do
      # Advanced test combining all semantic cases
      modalities = %{
        # Emotional category - one present with zero
        emotional_contagion: 0.0,

        # Content shareability - mixed: one zero, one high, one missing
        # Present but zero
        storytelling: 0.0,
        # Present and high
        humor: 0.9,
        # metaphor_usage missing

        # Social amplification - high score
        influence_tactics: 0.8

        # Engagement triggers - missing entirely
        # recognition_seeking missing
      }

      result = ViralityScorer.score(modalities)

      # Emotional: 0.0 (single modality present with zero)
      assert result.subscores.emotional_contagion == 0.0

      # Content shareability: (0.0 * 0.95 + 0.9 * 0.9) / (0.95 + 0.9) = 0.81 / 1.85 = 0.438
      # Note: metaphor_usage, wisdom_expression, teaching_approach weights NOT in denominator (missing)
      assert_in_delta result.subscores.content_shareability, 0.438, 0.01

      # Social amplification: 0.8 (single modality present)
      assert result.subscores.social_amplification == 0.8

      # Engagement triggers: 0.0 (no modalities present)
      assert result.subscores.engagement_triggers == 0.0

      # Verify proper reweighting occurred
      assert result.share_score == result.subscores.content_shareability
      assert result.reach_score == result.subscores.social_amplification
    end
  end

  describe "canonical subscore contract compliance" do
    test "canonical keys exist in result" do
      modalities = %{
        storytelling: 0.7,
        emotional_contagion: 0.5,
        influence_tactics: 0.8,
        # Changed from recognition_seeking (which is social_amplification)
        question_formulation: 0.6
      }

      result = ViralityScorer.score(modalities)

      # Canonical keys must exist
      assert Map.has_key?(result, :reach_score)
      assert Map.has_key?(result, :share_score)
      assert Map.has_key?(result, :comment_score)
      assert Map.has_key?(result, :risk_score)

      # Canonical keys should have valid numeric values
      assert is_float(result.reach_score)
      assert is_float(result.share_score)
      assert is_float(result.comment_score)
      assert is_float(result.risk_score)

      # Risk score should be inverse of engagement when engagement modalities are present
      expected_risk = 1.0 - result.subscores.engagement_triggers
      assert_in_delta result.risk_score, expected_risk, 0.01
    end

    test "backward compatibility - domain-specific subscores still exist" do
      modalities = %{storytelling: 0.5}

      result = ViralityScorer.score(modalities)

      # Domain-specific keys should still exist for backward compatibility
      assert Map.has_key?(result, :subscores)
      assert Map.has_key?(result.subscores, :emotional_contagion)
      assert Map.has_key?(result.subscores, :social_amplification)
      assert Map.has_key?(result.subscores, :content_shareability)
      assert Map.has_key?(result.subscores, :engagement_triggers)
    end

    test "canonical mapping correctness" do
      modalities = %{
        # content_shareability -> share_score
        storytelling: 0.7,
        # emotional_contagion -> comment_score
        emotional_contagion: 0.5,
        # social_amplification -> reach_score
        influence_tactics: 0.8,
        # engagement_triggers -> 1.0 - risk_score (fixed: was recognition_seeking)
        question_formulation: 0.6
      }

      result = ViralityScorer.score(modalities)

      # Verify canonical mapping
      assert result.share_score == result.subscores.content_shareability
      assert result.comment_score == result.subscores.emotional_contagion
      assert result.reach_score == result.subscores.social_amplification
      assert_in_delta result.risk_score, 1.0 - result.subscores.engagement_triggers, 0.01
    end
  end

  describe "API clarity metadata (semantics, version, limitations)" do
    test "includes semantics map with canonical key explanations" do
      modalities = %{
        storytelling: 0.8,
        emotional_contagion: 0.6
      }

      result = ViralityScorer.score(modalities)

      # Semantics map must exist
      assert Map.has_key?(result, :semantics)
      assert is_map(result.semantics)

      # All canonical keys must have semantic documentation
      assert Map.has_key?(result.semantics, :reach_score)
      assert Map.has_key?(result.semantics, :share_score)
      assert Map.has_key?(result.semantics, :comment_score)
      assert Map.has_key?(result.semantics, :risk_score)

      # Semantic descriptions must be strings
      assert is_binary(result.semantics.reach_score)
      assert is_binary(result.semantics.share_score)
      assert is_binary(result.semantics.comment_score)
      assert is_binary(result.semantics.risk_score)

      # Verify key semantic caveats are documented (case-insensitive)
      assert String.downcase(result.semantics.reach_score) =~ "proxy"
      assert String.downcase(result.semantics.risk_score) =~ "inverse"
    end

    test "includes version identifier for scoring contract" do
      modalities = %{humor: 0.5}

      result = ViralityScorer.score(modalities)

      # Version must exist
      assert Map.has_key?(result, :version)
      assert is_binary(result.version)

      # Version follows semantic versioning pattern
      assert result.version =~ ~r/virality_v\d+/
      assert result.version == "virality_v1"
    end

    test "includes limitations list documenting scoring constraints" do
      modalities = %{social_initiation: 0.7}

      result = ViralityScorer.score(modalities)

      # Limitations must exist
      assert Map.has_key?(result, :limitations)
      assert is_list(result.limitations)
      assert length(result.limitations) > 0

      # All limitations must be strings
      assert Enum.all?(result.limitations, &is_binary/1)

      # Verify key limitations are documented (case-insensitive)
      limitations_text = result.limitations |> Enum.join(" ") |> String.downcase()
      assert limitations_text =~ "approximation"
      # matches "inverted"
      assert limitations_text =~ "invert"
      assert limitations_text =~ "zero score"
    end

    test "metadata does not affect numeric outputs (backward compatibility)" do
      modalities = %{
        storytelling: 0.9,
        emotional_contagion: 0.8,
        social_initiation: 0.7
      }

      result = ViralityScorer.score(modalities)

      # Verify all numeric scores still exist and are valid
      assert is_float(result.viral_potential)
      assert result.viral_potential >= 0.0 and result.viral_potential <= 1.0

      assert is_float(result.reach_score)
      assert is_float(result.share_score)
      assert is_float(result.comment_score)
      assert is_float(result.risk_score)

      # Subscores unchanged
      assert Map.has_key?(result.subscores, :emotional_contagion)
      assert Map.has_key?(result.subscores, :social_amplification)
      assert Map.has_key?(result.subscores, :content_shareability)
      assert Map.has_key?(result.subscores, :engagement_triggers)

      # Legacy _version field maintained
      assert Map.has_key?(result, :_version)
      assert result._version == "1.0.0"
    end
  end
end
