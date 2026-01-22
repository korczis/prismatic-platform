defmodule Sparkline.PlatformIntelligence.ViralThresholdIntegrationTest do
  use ExUnit.Case
  alias Sparkline.PlatformIntelligence.Builder

  describe "viral detection threshold exposure" do
    test "includes viral_detection_threshold in decision_gates_summary" do
      # Mock analysis result with real gates
      analysis_result = %{
        platform_gates: %{
          platforms: %{
            x: %{gate_type: :retweet_velocity, passes_gate: true, gate_pass_probability: 0.85}
          },
          summary: %{
            best_platform: :x,
            best_platform_probability: 0.85,
            average_gate_probability: 0.85,
            viral_potential_detected: true,
            recommended_platforms: [:x]
          }
        }
      }

      request_params = %{platform: "x"}

      # Build platform intelligence
      result = Builder.build(analysis_result, request_params)

      # Verify viral_detection_threshold is included
      assert result["decision_gates_summary"]["viral_detection_threshold"] == 0.1
      assert result["decision_gates_summary"]["viral_potential_detected"] == true
    end

    test "includes viral_detection_threshold even when viral not detected" do
      # Mock analysis result with viral_potential_detected = false
      analysis_result = %{
        platform_gates: %{
          platforms: %{
            x: %{gate_type: :retweet_velocity, passes_gate: false, gate_pass_probability: 0.4}
          },
          summary: %{
            best_platform: :x,
            best_platform_probability: 0.4,
            average_gate_probability: 0.4,
            viral_potential_detected: false,
            recommended_platforms: []
          }
        }
      }

      request_params = %{platform: "x"}

      # Build platform intelligence
      result = Builder.build(analysis_result, request_params)

      # Verify viral_detection_threshold is included even when false
      assert result["decision_gates_summary"]["viral_detection_threshold"] == 0.1
      assert result["decision_gates_summary"]["viral_potential_detected"] == false
    end

    test "includes viral_detection_threshold in empty summary" do
      # Mock analysis result with no gates
      analysis_result = %{}
      request_params = %{platform: "x"}

      # Build platform intelligence
      result = Builder.build(analysis_result, request_params)

      # Verify viral_detection_threshold is included in empty summary
      assert result["decision_gates_summary"]["viral_detection_threshold"] == 0.1
      assert result["decision_gates_summary"]["viral_potential_detected"] == false
    end
  end
end
