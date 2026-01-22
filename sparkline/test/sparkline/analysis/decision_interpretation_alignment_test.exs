defmodule Sparkline.Analysis.DecisionInterpretationAlignmentTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.ResponseFormatter

  describe "decision and interpretation alignment" do
    setup do
      # Mock input that would trigger "revise_content" decision
      input = %{
        platform: "twitter",
        timing: %{},
        request_id: "test-123",
        input_type: :text,
        input_metadata: %{}
      }

      {:ok, input: input}
    end

    test "revise_content decision should have meaningful interpretation, not 'no issues identified'",
         %{input: input} do
      # Create an analysis result that triggers "revise_content" decision
      # Based on make_posting_decision logic:
      # - confidence >= 0.5 or (confidence >= 0.4 and uncertainty <= 0.5) -> "revise_content"
      analysis_result = %{
        # Above 0.5 but below 0.7
        confidence_score: 0.55,
        epistemic: %{confidence: 0.55},
        # Low uncertainty
        epistemic_split: %{uncertainty_sources: []},
        # Some weak signals present
        weak_signals: ["signal1", "signal2"],
        # Low viral probability
        distribution_simulation: %{viral_probability: 0.25},
        epistemic_metadata: %{epistemic_status: :moderate_confidence},
        platform_gates: %{
          platform_scores: %{"twitter" => 0.5},
          primary_platform: "twitter"
        },
        trait_analysis: %{
          virality_scores: %{viral_potential: 0.25},
          trait_profile: %{}
        },
        counterfactuals: %{scenarios: []},
        processing_time_ms: 100,
        deterministic_seed: "test-seed"
      }

      # Test without LLM interpretation (template-based)
      response = ResponseFormatter.format_response(analysis_result, input, false)

      # Verify decision is "revise_content"
      assert response.analysis.decision == "revise_content"
      assert response.analysis.decision_label == "Revise content"

      # Verify interpretation is NOT "no issues identified"
      refute response.interpretation.what_is_happening ==
               "No specific issues identified in content",
             "Interpretation should not say 'no issues' when decision is 'revise_content'. Got: #{response.interpretation.what_is_happening}"

      # Verify interpretation mentions actual issues
      assert response.interpretation.what_is_happening =~ "triggers" ||
               response.interpretation.what_is_happening =~ "engagement" ||
               response.interpretation.what_is_happening =~ "signal" ||
               response.interpretation.what_is_happening =~ "social proof" ||
               response.interpretation.what_is_happening =~ "shareability",
             "Interpretation should mention actual issues when decision is 'revise_content'. Got: #{response.interpretation.what_is_happening}"

      # Verify why_this_limits is meaningful
      refute response.interpretation.why_this_limits ==
               "Content meets platform engagement patterns",
             "why_this_limits should explain limitations when decision is 'revise_content'"
    end

    test "post decision should have positive interpretation", %{input: input} do
      # Create an analysis result that triggers "post" decision
      # Based on make_posting_decision logic:
      # - confidence >= 0.7 and uncertainty <= 0.3 and engagement_score >= 0.6 -> "post"
      analysis_result = %{
        confidence_score: 0.8,
        epistemic: %{confidence: 0.8},
        # Low uncertainty
        epistemic_split: %{uncertainty_sources: []},
        # No weak signals
        weak_signals: [],
        # High viral probability
        distribution_simulation: %{viral_probability: 0.7},
        epistemic_metadata: %{epistemic_status: :high_confidence},
        platform_gates: %{
          platform_scores: %{"twitter" => 0.8},
          primary_platform: "twitter"
        },
        trait_analysis: %{
          virality_scores: %{viral_potential: 0.7},
          trait_profile: %{}
        },
        counterfactuals: %{scenarios: []},
        processing_time_ms: 100,
        deterministic_seed: "test-seed"
      }

      # Test without LLM interpretation (template-based)
      response = ResponseFormatter.format_response(analysis_result, input, false)

      # Verify decision is "post"
      assert response.analysis.decision == "post"
      assert response.analysis.decision_label == "Post"

      # Verify interpretation is positive/neutral (no issues)
      assert response.interpretation.what_is_happening ==
               "No specific issues identified in content" ||
               response.interpretation.what_is_happening == "Content analysis completed"

      assert response.interpretation.why_this_limits ==
               "Content meets platform engagement patterns" ||
               response.interpretation.why_this_limits ==
                 "Engagement analysis available in counterfactuals"
    end

    test "do_not_post decision should have critical interpretation", %{input: input} do
      # Create an analysis result that triggers "do_not_post" decision
      # Based on make_posting_decision logic:
      # - Default case (low confidence, high uncertainty) -> "do_not_post"
      analysis_result = %{
        confidence_score: 0.3,
        epistemic: %{confidence: 0.3},
        # High uncertainty
        epistemic_split: %{uncertainty_sources: ["source1", "source2", "source3"]},
        # Many weak signals
        weak_signals: ["signal1", "signal2", "signal3"],
        # Very low viral probability
        distribution_simulation: %{viral_probability: 0.1},
        epistemic_metadata: %{epistemic_status: :insufficient_signal},
        platform_gates: %{
          platform_scores: %{"twitter" => 0.3},
          primary_platform: "twitter"
        },
        trait_analysis: %{
          virality_scores: %{viral_potential: 0.1},
          trait_profile: %{}
        },
        counterfactuals: %{scenarios: []},
        processing_time_ms: 100,
        deterministic_seed: "test-seed"
      }

      # Test without LLM interpretation (template-based)
      response = ResponseFormatter.format_response(analysis_result, input, false)

      # Verify decision is "do_not_post"
      assert response.analysis.decision == "do_not_post"
      assert response.analysis.decision_label == "Do not post"

      # Verify interpretation mentions issues
      refute response.interpretation.what_is_happening ==
               "No specific issues identified in content",
             "Interpretation should identify issues when decision is 'do_not_post'"

      # Should mention specific problems
      assert response.interpretation.what_is_happening =~ "closed" ||
               response.interpretation.what_is_happening =~ "trigger" ||
               response.interpretation.what_is_happening =~ "signal" ||
               response.interpretation.what_is_happening =~ "facts" ||
               response.interpretation.what_is_happening =~ "observation" ||
               response.interpretation.what_is_happening =~ "social proof" ||
               response.interpretation.what_is_happening =~ "shareability" ||
               response.interpretation.what_is_happening =~ "missing",
             "Interpretation should mention specific issues for 'do_not_post' decision. Got: #{response.interpretation.what_is_happening}"
    end
  end
end
