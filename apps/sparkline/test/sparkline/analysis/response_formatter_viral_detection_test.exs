defmodule Sparkline.Analysis.ResponseFormatterViralDetectionTest do
  @moduledoc """
  Regression tests for viral detection explanation clarity in response formatting.

  These tests ensure that the clarifying sentence about viral_potential_detected
  is included in explanations when detection data is available.
  """
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.{Input, ResponseFormatter}

  describe "viral detection explanation clarity" do
    test "includes viral detection clarification when detection is false" do
      # Test case: viral_potential = 0.488 (48.8%), but detection = false due to threshold
      analysis_result = %{
        confidence_score: 0.75,
        epistemic_metadata: %{epistemic_status: :moderate_confidence},
        # Below 0.1 threshold
        distribution_simulation: %{viral_probability: 0.08},
        platform_gates: %{
          summary: %{
            viral_potential_detected: false,
            viral_detection_threshold: 0.1
          }
        },
        weak_signals: [],
        counterfactuals: %{scenarios: []},
        trait_analysis: %{
          status: "complete",
          method: "direct_trait_scoring",
          trait_profile: %{},
          # 48.8%
          virality_scores: %{viral_potential: 0.488}
        },
        processing_time_ms: 100,
        deterministic_seed: 42
      }

      input = %Input{
        request_id: "test-detection-false",
        platform: "x",
        timing: "immediate",
        input_type: :text,
        content: "test content",
        input_metadata: %{}
      }

      response = ResponseFormatter.format_response(analysis_result, input, false)
      why_explanations = response.explanations.why

      # Should include the viral potential explanation
      viral_explanation = Enum.find(why_explanations, &String.contains?(&1, "viral potential"))
      assert viral_explanation != nil
      assert viral_explanation =~ "48.8% viral potential"

      # Should include the clarifying detection explanation
      detection_explanation =
        Enum.find(why_explanations, &String.contains?(&1, "Viral detection:"))

      assert detection_explanation != nil

      assert detection_explanation =~
               "Viral detection: false (gate threshold: 10.0%) — detection is gate-based and only turns true when a platform gate exceeds its threshold; viral potential is a separate continuous score."
    end

    test "includes viral detection clarification when detection is true" do
      # Test case: viral_potential = 0.754 (75.4%), detection = true (above threshold)
      analysis_result = %{
        confidence_score: 0.85,
        epistemic_metadata: %{epistemic_status: :high_confidence},
        # Above 0.1 threshold
        distribution_simulation: %{viral_probability: 0.15},
        platform_gates: %{
          summary: %{
            viral_potential_detected: true,
            viral_detection_threshold: 0.1
          }
        },
        weak_signals: [],
        counterfactuals: %{scenarios: []},
        trait_analysis: %{
          status: "complete",
          method: "direct_trait_scoring",
          trait_profile: %{},
          # 75.4%
          virality_scores: %{viral_potential: 0.754}
        },
        processing_time_ms: 120,
        deterministic_seed: 84
      }

      input = %Input{
        request_id: "test-detection-true",
        platform: "x",
        timing: "immediate",
        input_type: :text,
        content: "test high viral potential content",
        input_metadata: %{}
      }

      response = ResponseFormatter.format_response(analysis_result, input, false)
      why_explanations = response.explanations.why

      # Should include the viral potential explanation
      viral_explanation = Enum.find(why_explanations, &String.contains?(&1, "viral potential"))
      assert viral_explanation != nil
      assert viral_explanation =~ "75.4% viral potential"

      # Should include the clarifying detection explanation
      detection_explanation =
        Enum.find(why_explanations, &String.contains?(&1, "Viral detection:"))

      assert detection_explanation != nil

      assert detection_explanation =~
               "Viral detection: true (gate threshold: 10.0%) — detection is gate-based and only turns true when a platform gate exceeds its threshold; viral potential is a separate continuous score."
    end

    test "no viral detection explanation when platform_gates missing" do
      # Test case: No platform gates data - should not include detection explanation
      analysis_result = %{
        confidence_score: 0.7,
        epistemic_metadata: %{epistemic_status: :moderate_confidence},
        distribution_simulation: %{viral_probability: 0.4},
        # No decision_gates_summary
        platform_intelligence: %{platform_scores: %{"x" => 0.5}},
        weak_signals: [],
        counterfactuals: %{scenarios: []},
        trait_analysis: %{
          status: "complete",
          method: "direct_trait_scoring",
          trait_profile: %{},
          virality_scores: %{viral_potential: 0.35}
        },
        processing_time_ms: 150,
        deterministic_seed: 126
      }

      input = %Input{
        request_id: "test-no-gates",
        platform: "x",
        timing: "immediate",
        input_type: :text,
        content: "test content",
        input_metadata: %{}
      }

      response = ResponseFormatter.format_response(analysis_result, input, false)
      why_explanations = response.explanations.why

      # Should include the viral potential explanation
      viral_explanation = Enum.find(why_explanations, &String.contains?(&1, "viral potential"))
      assert viral_explanation != nil
      assert viral_explanation =~ "35.0% viral potential"

      # Should NOT include detection explanation when gates data missing
      detection_explanation =
        Enum.find(why_explanations, &String.contains?(&1, "Viral detection:"))

      assert detection_explanation == nil
    end
  end
end
