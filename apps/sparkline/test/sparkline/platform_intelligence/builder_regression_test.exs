defmodule Sparkline.PlatformIntelligence.BuilderRegressionTest do
  @moduledoc """
  Regression test for Platform Decision Gates UI requirements.

  Tests that validate:
  - Response contains indication of 'best platform' (or equivalent)
  - Response does NOT show legacy fallback message when decision_gates_available is true
  """

  use ExUnit.Case, async: true

  alias Sparkline.PlatformIntelligence.Builder

  @tag :ui_regression
  describe "Platform Decision Gates UI Regression Requirements" do
    test "Builder provides best platform data and no fallback when real gates present" do
      # Create analysis result that has real decision gates
      # This is the structure that CoreEngine actually produces
      analysis_result = %{
        platform_decision_gates: %{
          primary_platform: :linkedin,
          platform_scores: %{linkedin: 0.94, x: 0.76},
          gates: %{
            linkedin: %{
              gate_type: "professional_engagement",
              threshold: 0.75,
              measured_value: 0.88,
              passes_gate: true,
              gate_pass_probability: 0.94,
              expected_reach_multiplier: 4.5,
              viral_amplification_likely: true,
              notes: "High professional relevance detected"
            }
          },
          gates_summary: %{
            best_platform: :linkedin,
            best_platform_probability: 0.94,
            average_gate_probability: 0.85,
            viral_potential_detected: true,
            recommended_platforms: [:linkedin, :x]
          }
        }
      }

      request_params = %{platform: "linkedin"}

      # Build the platform intelligence
      result = Builder.build(analysis_result, request_params)

      # REGRESSION TEST REQUIREMENTS FROM USER:
      # 1. Response HTML contains 'best platform' (or equivalent)
      # Check that the data structure has best_platform information
      assert result["decision_gates_summary"]["best_platform"] != nil,
             "Regression: Must have best_platform in decision_gates_summary"

      # The template will render this as "Best Platform: LINKEDIN"
      assert result["decision_gates_summary"]["best_platform"] == "linkedin",
             "Regression: best_platform should be present and match expected value"

      # 2. Does NOT show the legacy fallback message when decision_gates_available is true
      # The template shows fallback when decision_gates is empty or nil
      # So we verify that decision_gates has data (not empty)
      assert result["decision_gates"] != nil and result["decision_gates"] != %{},
             "Regression: decision_gates must have data to prevent fallback message"

      # Additional check: gates_summary should have data
      assert result["decision_gates_summary"] != nil,
             "Regression: decision_gates_summary must be present"

      # When these conditions are met, the template will:
      # - Show "Best Platform: LINKEDIN" (requirement 1)
      # - NOT show "Decision gates not available" (requirement 2)
    end

    test "Builder provides best platform for X/Twitter" do
      # Test with X platform to ensure platform-agnostic behavior
      analysis_result = %{
        platform_decision_gates: %{
          primary_platform: :x,
          platform_scores: %{x: 0.89},
          gates: %{
            x: %{
              gate_type: "viral_velocity",
              passes_gate: true,
              gate_pass_probability: 0.89,
              expected_reach_multiplier: 5.2
            }
          },
          gates_summary: %{
            best_platform: :x,
            best_platform_probability: 0.89,
            viral_potential_detected: true
          }
        }
      }

      request_params = %{platform: "x"}
      result = Builder.build(analysis_result, request_params)

      # Verify best platform is present for X
      assert result["decision_gates_summary"]["best_platform"] == "x",
             "Regression: X/Twitter must be shown as best platform"

      # Verify gates data exists (prevents fallback)
      assert result["decision_gates"]["x"] != nil,
             "Regression: X/Twitter gate data must be present"
    end

    test "Builder correctly indicates when to show fallback (negative case)" do
      # Test the case where fallback SHOULD be shown (no real gates)
      analysis_result = %{
        # Only legacy platform_gates, no platform_decision_gates
        platform_gates: %{
          primary_platform: :facebook,
          platform_scores: %{facebook: 0.75},
          gates_passed: [:facebook]
        }
      }

      request_params = %{platform: "facebook"}
      result = Builder.build(analysis_result, request_params)

      # In this case, there should be NO real decision_gates
      # This is when the UI would show "Decision gates not available"
      assert result["decision_gates"] == %{} or result["decision_gates"] == nil,
             "When no real gates, decision_gates should be empty"

      # And no best_platform in summary (or empty summary)
      best_platform = get_in(result, ["decision_gates_summary", "best_platform"])

      assert best_platform == nil or best_platform == "",
             "When no real gates, best_platform should be empty/nil"
    end
  end
end
