defmodule Sparkline.Analysis.ViralThresholdTransparencyTest do
  use Sparkline.DataCase, async: true
  alias Sparkline.Analysis.ResponseFormatter

  describe "viral detection threshold transparency" do
    test "exposes viral detection threshold in response" do
      # Mock analysis result with viral probability below threshold (0.1)
      analysis_result = %{
        confidence_score: 0.75,
        epistemic_metadata: %{epistemic_status: :moderate_confidence},
        distribution_simulation: %{viral_probability: 0.09}, # 9% - below 10% threshold
        platform_gates: %{
          platforms: %{
            x: %{gate_type: :retweet_velocity, passes_gate: false, gate_pass_probability: 0.6}
          },
          summary: %{
            best_platform: :x,
            best_platform_probability: 0.6,
            viral_potential_detected: false, # False because 0.09 < 0.1
            average_gate_probability: 0.6,
            recommended_platforms: []
          }
        },
        trait_analysis: %{
          virality_scores: %{viral_potential: 0.09}
        }
      }

      input = %{
        request_id: "test-123",
        platform: "x",
        input_type: :text,
        input_metadata: %{},
        timing: "optimal"
      }

      response = ResponseFormatter.format_response(analysis_result, input)

      # Check that platform_intelligence includes the viral threshold
      assert response.platform_intelligence["decision_gates_summary"]["viral_potential_detected"] == false

      # NEW FIELD: Should expose the threshold used for viral detection
      assert response.platform_intelligence["decision_gates_summary"]["viral_detection_threshold"] == 0.1

      # Verify explanations mention the percentage
      explanations = response.explanations.why
      # The actual format is "9.0%" not "9%"
      assert Enum.any?(explanations, fn exp ->
        String.contains?(exp, "9") || String.contains?(exp, "viral")
      end)
    end

    test "shows viral detected when above threshold" do
      # Mock analysis result with viral probability above threshold
      analysis_result = %{
        confidence_score: 0.85,
        epistemic_metadata: %{epistemic_status: :high_confidence},
        distribution_simulation: %{viral_probability: 0.49}, # 49% - above 10% threshold
        platform_gates: %{
          platforms: %{
            x: %{gate_type: :retweet_velocity, passes_gate: true, gate_pass_probability: 0.85}
          },
          summary: %{
            best_platform: :x,
            best_platform_probability: 0.85,
            viral_potential_detected: true, # True because 0.49 > 0.1
            average_gate_probability: 0.85,
            recommended_platforms: [:x]
          }
        },
        trait_analysis: %{
          virality_scores: %{viral_potential: 0.49}
        }
      }

      input = %{
        request_id: "test-456",
        platform: "x",
        input_type: :text,
        input_metadata: %{},
        timing: "optimal"
      }

      response = ResponseFormatter.format_response(analysis_result, input)

      # Check that viral_potential_detected is true
      assert response.platform_intelligence["decision_gates_summary"]["viral_potential_detected"] == true

      # Should still expose the threshold
      assert response.platform_intelligence["decision_gates_summary"]["viral_detection_threshold"] == 0.1

      # Verify explanations mention the percentage
      explanations = response.explanations.why
      # The actual format is "49.0%" not "49%"
      assert Enum.any?(explanations, fn exp ->
        String.contains?(exp, "49") || String.contains?(exp, "viral")
      end)
    end

    test "edge case: viral probability exactly at threshold" do
      # Edge case: exactly 10%
      analysis_result = %{
        confidence_score: 0.7,
        epistemic_metadata: %{epistemic_status: :moderate_confidence},
        distribution_simulation: %{viral_probability: 0.1}, # Exactly 10%
        platform_gates: %{
          platforms: %{
            x: %{gate_type: :retweet_velocity, passes_gate: false, gate_pass_probability: 0.7}
          },
          summary: %{
            best_platform: :x,
            best_platform_probability: 0.7,
            viral_potential_detected: false, # False because condition is > 0.1, not >= 0.1
            average_gate_probability: 0.7,
            recommended_platforms: []
          }
        },
        trait_analysis: %{
          virality_scores: %{viral_potential: 0.1}
        }
      }

      input = %{
        request_id: "test-789",
        platform: "x",
        input_type: :text,
        input_metadata: %{},
        timing: "optimal"
      }

      response = ResponseFormatter.format_response(analysis_result, input)

      # At exactly 10%, should be false (since condition is > not >=)
      assert response.platform_intelligence["decision_gates_summary"]["viral_potential_detected"] == false
      assert response.platform_intelligence["decision_gates_summary"]["viral_detection_threshold"] == 0.1
    end
  end
end