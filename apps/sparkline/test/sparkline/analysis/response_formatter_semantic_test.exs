defmodule Sparkline.Analysis.ResponseFormatterSemanticTest do
  @moduledoc """
  Regression tests for semantic consistency in response formatting.

  These tests ensure that explanation text matches actual numeric values
  and terminology is consistent across response fields.
  """
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.{Input, ResponseFormatter}

  describe "explanation semantic consistency" do
    test "viral potential explanation matches numeric precision" do
      # Test case: viral_potential = 0.545 should show "54.5% viral potential"
      analysis_result = %{
        confidence_score: 0.75,
        epistemic_metadata: %{epistemic_status: :moderate_confidence},
        distribution_simulation: %{viral_probability: 0.4},
        platform_gates: %{platform_scores: %{"x" => 0.6}},
        weak_signals: [],
        counterfactuals: %{scenarios: []},
        trait_analysis: %{
          status: "complete",
          method: "direct_trait_scoring",
          trait_profile: %{},
          virality_scores: %{viral_potential: 0.545}
        },
        processing_time_ms: 100,
        deterministic_seed: 42
      }

      input = %Input{
        request_id: "test-545",
        platform: "x",
        timing: "immediate",
        input_type: :text,
        content: "test content",
        input_metadata: %{}
      }

      response = ResponseFormatter.format_response(analysis_result, input, false)
      why_explanations = response.explanations.why

      # Should say "viral potential" not "viral probability"
      viral_explanation = Enum.find(why_explanations, &String.contains?(&1, "viral potential"))
      assert viral_explanation != nil, "Expected viral potential explanation"

      # Should show precise percentage (54.5% not 55%)
      assert viral_explanation =~ "54.5% viral potential"
      refute viral_explanation =~ "55% viral potential"
      refute viral_explanation =~ "viral probability"
    end

    test "limited viral potential explanation uses correct precision" do
      # Test case: viral_potential = 0.234 should show "23.4% viral potential"
      analysis_result = %{
        confidence_score: 0.6,
        epistemic_metadata: %{epistemic_status: :moderate_confidence},
        distribution_simulation: %{viral_probability: 0.234},
        platform_gates: %{platform_scores: %{"linkedin" => 0.5}},
        weak_signals: [],
        counterfactuals: %{scenarios: []},
        trait_analysis: %{
          status: "complete",
          method: "direct_trait_scoring",
          trait_profile: %{},
          virality_scores: %{viral_potential: 0.234}
        },
        processing_time_ms: 120,
        deterministic_seed: 84
      }

      input = %Input{
        request_id: "test-234",
        platform: "linkedin",
        timing: "immediate",
        input_type: :text,
        content: "test content",
        input_metadata: %{}
      }

      response = ResponseFormatter.format_response(analysis_result, input, false)
      why_explanations = response.explanations.why

      # Should show precise percentage for limited potential
      viral_explanation =
        Enum.find(why_explanations, &String.contains?(&1, "Limited viral potential"))

      assert viral_explanation != nil, "Expected limited viral potential explanation"
      assert viral_explanation =~ "23.4%"
      refute viral_explanation =~ "23%"
    end

    test "template interpretation always has required object structure" do
      analysis_result = %{
        confidence_score: 0.8,
        epistemic_metadata: %{epistemic_status: :moderate_confidence},
        distribution_simulation: %{viral_probability: 0.4},
        platform_gates: %{platform_scores: %{"x" => 0.7}},
        weak_signals: [],
        counterfactuals: %{scenarios: []},
        trait_analysis: %{
          status: "complete",
          method: "direct_trait_scoring",
          trait_profile: %{},
          virality_scores: %{viral_potential: 0.4}
        },
        processing_time_ms: 150,
        deterministic_seed: 126
      }

      input = %Input{
        request_id: "test-400",
        platform: "x",
        timing: "immediate",
        input_type: :text,
        content: "test content",
        input_metadata: %{}
      }

      # Test template interpretation (interpret=false)
      response_no_llm = ResponseFormatter.format_response(analysis_result, input, false)

      # Should have interpretation object with required keys
      assert Map.has_key?(response_no_llm, :interpretation)
      interpretation = response_no_llm.interpretation

      # Required keys per contract
      assert Map.has_key?(interpretation, :headline)
      assert Map.has_key?(interpretation, :summary)
      assert Map.has_key?(interpretation, :what_is_happening)
      assert Map.has_key?(interpretation, :why_this_limits)

      # All values should be strings, not nil
      assert is_binary(interpretation.headline)
      assert is_binary(interpretation.summary)
      assert is_binary(interpretation.what_is_happening)
      assert is_binary(interpretation.why_this_limits)
    end
  end
end
