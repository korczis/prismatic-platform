defmodule Sparkline.PlatformIntelligence.DeltaConsistencyTest do
  @moduledoc """
  DELTA SQUAD test to verify platform recommendation consistency.

  Ensures that:
  1. optimal_platform == decision_gates_summary.best_platform
  2. gates_passed includes all platforms where passes_gate == true
  3. Platform recommendations are consistent across all fields
  """
  use ExUnit.Case, async: true

  alias Sparkline.PlatformIntelligence.Builder

  describe "platform recommendation consistency" do
    test "optimal_platform matches best_platform in decision_gates_summary" do
      # Test with real gates available
      analysis_result = %{
        platform_gates: %{
          primary_platform: :linkedin,
          platform_scores: %{
            linkedin: 0.85,
            facebook: 0.72,
            x: 0.65
          }
        },
        platform_decision_gates: %{
          platforms: %{
            linkedin: %{
              gate_type: :engagement_ratio,
              passes_gate: false,
              gate_pass_probability: 0.45
            },
            facebook: %{
              gate_type: :meaningful_interaction,
              passes_gate: true,
              gate_pass_probability: 0.78
            },
            x: %{gate_type: :retweet_velocity, passes_gate: false, gate_pass_probability: 0.32}
          },
          summary: %{
            best_platform: :facebook,
            best_platform_probability: 0.78,
            average_gate_probability: 0.52,
            viral_potential_detected: false,
            recommended_platforms: [:facebook]
          }
        }
      }

      request_params = %{platform: "linkedin"}

      result = Builder.build(analysis_result, request_params)

      # Verify optimal_platform uses real gates best_platform when available
      assert result["optimal_platform"] == "facebook"
      assert result["decision_gates_summary"]["best_platform"] == "facebook"
      assert result["optimal_platform"] == result["decision_gates_summary"]["best_platform"]
    end

    test "gates_passed includes all platforms where passes_gate is true" do
      analysis_result = %{
        platform_gates: %{
          platform_scores: %{
            # Below 0.7 threshold
            linkedin: 0.45,
            # Below 0.7 threshold
            facebook: 0.68,
            # Above 0.7 threshold
            instagram: 0.73,
            # Above 0.7 threshold
            x: 0.81
          }
        },
        platform_decision_gates: %{
          platforms: %{
            linkedin: %{passes_gate: true, gate_pass_probability: 0.88},
            facebook: %{passes_gate: true, gate_pass_probability: 0.76},
            instagram: %{passes_gate: false, gate_pass_probability: 0.42},
            x: %{passes_gate: false, gate_pass_probability: 0.35}
          },
          summary: %{
            best_platform: :linkedin,
            best_platform_probability: 0.88
          }
        }
      }

      request_params = %{platform: "x"}

      result = Builder.build(analysis_result, request_params)

      # gates_passed should include platforms where passes_gate == true
      # Not based on score threshold when real gates are available
      gates_passed = result["gates_passed"]
      assert "linkedin" in gates_passed
      assert "facebook" in gates_passed
      refute "instagram" in gates_passed
      refute "x" in gates_passed
    end

    test "legacy mode uses score-based gates_passed when real gates unavailable" do
      # Only legacy platform_gates, no platform_decision_gates
      analysis_result = %{
        platform_gates: %{
          primary_platform: :x,
          platform_scores: %{
            # Below 0.7
            linkedin: 0.45,
            # Below 0.7
            facebook: 0.68,
            # Above 0.7
            instagram: 0.73,
            # Above 0.7
            x: 0.81
          }
        }
      }

      request_params = %{platform: "linkedin"}

      result = Builder.build(analysis_result, request_params)

      # In legacy mode, gates_passed uses score > 0.7 threshold
      gates_passed = result["gates_passed"]
      refute "linkedin" in gates_passed
      refute "facebook" in gates_passed
      assert "instagram" in gates_passed
      assert "x" in gates_passed

      # optimal_platform should use primary_platform from legacy gates
      assert result["optimal_platform"] == "x"
    end

    test "handles missing or nil gate_summary gracefully" do
      analysis_result = %{
        platform_gates: %{
          primary_platform: :linkedin,
          platform_scores: %{linkedin: 0.85}
        },
        platform_decision_gates: %{
          platforms: %{
            linkedin: %{passes_gate: true}
          },
          summary: nil
        }
      }

      request_params = %{platform: "linkedin"}

      result = Builder.build(analysis_result, request_params)

      # Should fall back to legacy primary_platform
      assert result["optimal_platform"] == "linkedin"
      assert result["gates_passed"] == ["linkedin"]
    end

    test "normalizes threads to facebook consistently" do
      analysis_result = %{
        platform_gates: %{
          primary_platform: :threads,
          platform_scores: %{threads: 0.75}
        },
        platform_decision_gates: %{
          platforms: %{
            threads: %{passes_gate: true, gate_pass_probability: 0.82}
          },
          summary: %{
            best_platform: :threads,
            best_platform_probability: 0.82
          }
        }
      }

      request_params = %{platform: "threads"}

      result = Builder.build(analysis_result, request_params)

      # threads should be normalized to facebook everywhere
      assert result["optimal_platform"] == "facebook"
      assert result["decision_gates_summary"]["best_platform"] == "facebook"
      assert "facebook" in result["gates_passed"]
    end
  end

  describe "recommended_platforms consistency" do
    test "filters out 'none' and empty strings from recommended_platforms" do
      analysis_result = %{
        platform_decision_gates: %{
          platforms: %{},
          summary: %{
            best_platform: :linkedin,
            recommended_platforms: [:linkedin, :none, "", nil, :facebook]
          }
        }
      }

      request_params = %{platform: "linkedin"}

      result = Builder.build(analysis_result, request_params)

      recommended = result["decision_gates_summary"]["recommended_platforms"]
      assert recommended == ["linkedin", "facebook"]
      refute "none" in recommended
      refute "" in recommended
      refute nil in recommended
    end
  end
end
