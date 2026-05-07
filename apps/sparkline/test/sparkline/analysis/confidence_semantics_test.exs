defmodule Sparkline.Analysis.ConfidenceSemanticsTest do
  @moduledoc """
  Tests for semantic clarity improvements in confidence field naming.

  This test ensures:
  1. Legacy fields (confidence, trait_confidence) remain for backward compatibility
  2. New semantic clarity fields provide clearer meaning
  3. Values are correctly duplicated between legacy and new fields
  """
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.Input
  alias Sparkline.Analysis.ResponseFormatter

  describe "confidence field semantics" do
    setup do
      # Mock analysis result with both confidence types
      analysis_result = %{
        # Decision confidence
        confidence_score: 0.6,
        trait_analysis: %{
          trait_profile: %{
            openness: 0.80,
            conscientiousness: 0.82,
            extraversion: 0.79,
            agreeableness: 0.81,
            neuroticism: 0.20
          },
          virality_scores: %{
            viral_potential: 0.65
          }
        },
        distribution_simulation: %{
          viral_probability: 0.45
        },
        platform_gates: %{
          platform_scores: %{"linkedin" => 0.7}
        }
      }

      input = %Input{
        content: "Test content",
        platform: "linkedin",
        timing: "afternoon",
        input_type: :text,
        request_id: "test-123"
      }

      {:ok, %{analysis_result: analysis_result, input: input}}
    end

    test "analysis contains both legacy and semantic clarity fields", %{
      analysis_result: result,
      input: input
    } do
      response = ResponseFormatter.format_response(result, input)

      # Legacy field exists for backward compatibility
      assert response.analysis.confidence == 0.6

      # New semantic clarity field with same value
      assert response.analysis.decision_confidence == 0.6

      # Both should be identical
      assert response.analysis.confidence == response.analysis.decision_confidence
    end

    test "analysis_traits contains both legacy and semantic clarity fields", %{
      analysis_result: result,
      input: input
    } do
      response = ResponseFormatter.format_response(result, input)

      # Should have analysis_traits when trait_analysis present
      assert response.analysis_traits

      # Legacy field exists
      assert response.analysis_traits.trait_confidence

      # New semantic clarity field exists
      assert response.analysis_traits.trait_detection_reliability

      # Both should be identical
      assert response.analysis_traits.trait_confidence ==
               response.analysis_traits.trait_detection_reliability

      # Value should be reasonable based on variance calculation
      # With our test data variance, confidence should be around 0.765
      assert response.analysis_traits.trait_confidence > 0.7
      assert response.analysis_traits.trait_confidence < 0.8
    end

    test "semantic difference is clear between decision and trait confidence", %{
      analysis_result: result,
      input: input
    } do
      response = ResponseFormatter.format_response(result, input)

      # Decision confidence (posting worthiness)
      decision_conf = response.analysis.decision_confidence
      assert decision_conf == 0.6

      # Trait detection reliability (measurement consistency)
      trait_reliability = response.analysis_traits.trait_detection_reliability
      # Adjusted based on actual variance calculation
      assert trait_reliability > 0.7

      # These are DIFFERENT metrics and should typically have different values
      assert decision_conf != trait_reliability

      # Decision confidence affects posting decision
      # Because conf < 0.7
      assert response.analysis.decision == "revise_content"

      # Trait reliability is just measurement quality, doesn't affect decision
      # Even with 98% trait reliability, decision can still be "revise"
    end

    test "nil trait_analysis doesn't break semantic fields", %{input: input} do
      result_without_traits = %{
        confidence_score: 0.75,
        platform_gates: %{
          platform_scores: %{"linkedin" => 0.8}
        }
      }

      response = ResponseFormatter.format_response(result_without_traits, input)

      # Analysis confidence fields still work
      assert response.analysis.confidence == 0.75
      assert response.analysis.decision_confidence == 0.75

      # No analysis_traits when trait_analysis is nil
      assert response.analysis_traits == nil
    end

    test "epistemic confidence source works with semantic fields", %{input: input} do
      result_with_epistemic = %{
        # Different source for confidence
        epistemic: %{confidence: 0.55},
        trait_analysis: %{
          trait_profile: %{
            openness: 0.70,
            extraversion: 0.75,
            creativity: 0.72
          }
        }
      }

      response = ResponseFormatter.format_response(result_with_epistemic, input)

      # Should extract from epistemic.confidence
      assert response.analysis.confidence == 0.55
      assert response.analysis.decision_confidence == 0.55

      # Trait confidence still calculated from profile variance
      assert response.analysis_traits.trait_confidence
      assert response.analysis_traits.trait_detection_reliability
    end
  end

  describe "backward compatibility" do
    test "API response structure unchanged for existing clients" do
      result = %{
        confidence_score: 0.65,
        trait_analysis: %{
          trait_profile: %{
            openness: 0.8,
            creativity: 0.7,
            # Need at least 3 traits for confidence calculation
            extraversion: 0.75
          }
        }
      }

      input = %Input{
        content: "Test",
        platform: "twitter",
        timing: "morning",
        input_type: :text,
        request_id: "compat-test"
      }

      response = ResponseFormatter.format_response(result, input)

      # All original fields still present
      assert Map.has_key?(response.analysis, :confidence)
      assert Map.has_key?(response.analysis_traits, :trait_confidence)

      # Original field names work as before
      assert is_float(response.analysis.confidence)
      assert is_float(response.analysis_traits.trait_confidence)
    end
  end
end
