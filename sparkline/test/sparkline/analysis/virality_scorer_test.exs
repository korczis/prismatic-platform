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
        joy_expression: 0.5,  # Above 0.3 threshold
        stress_expression: 0.2,  # Below 0.3 threshold
        humor: 0.7  # Above 0.3 threshold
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
          social_amplification: 0.2,  # Weak
          content_shareability: 0.25,  # Weak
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
end