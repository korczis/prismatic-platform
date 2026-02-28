defmodule Sparkline.PlatformIntelligence.BuilderUIRegressionTest do
  @moduledoc """
  Regression test for Platform Decision Gates UI cleanup.

  Validates that when decision_gates_available is true, the Builder properly
  structures data so the UI renders gates without showing legacy fallback messages.
  """

  use ExUnit.Case, async: true

  alias Sparkline.PlatformIntelligence.Builder

  @tag :ui_regression
  describe "Platform Decision Gates UI Regression" do
    test "Builder returns decision gates data when available (no fallback message scenario)" do
      # Prepare analysis result with Platform Decision Gates
      analysis_result = %{
        # Core engine output with REAL decision gates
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
            },
            x: %{
              gate_type: "retweet_velocity",
              threshold: 0.70,
              measured_value: 0.72,
              passes_gate: true,
              gate_pass_probability: 0.76,
              expected_reach_multiplier: 2.1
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

      # CRITICAL REGRESSION TEST ASSERTIONS

      # 1. Must have decision_gates_available=true when gates are present
      assert result["decision_gates_available"] == true,
             "UI regression: decision_gates_available must be true when gates present"

      # 2. Must have platform_gates_mode set to "decision_gates" (not "legacy")
      assert result["platform_gates_mode"] == "decision_gates",
             "UI regression: platform_gates_mode must be 'decision_gates' not 'legacy'"

      # 3. Must have decision_gates data populated
      assert is_map(result["decision_gates"])

      assert Map.keys(result["decision_gates"]) |> length() > 0,
             "UI regression: decision_gates must contain gate data"

      # 4. Must have decision_gates_summary with best platform
      assert result["decision_gates_summary"]["best_platform"] == "linkedin",
             "UI regression: decision_gates_summary must specify best platform"

      assert result["decision_gates_summary"]["best_platform_probability"] == 0.94,
             "UI regression: best_platform_probability must be present"

      # 5. Verify recommended platforms are present
      assert is_list(result["decision_gates_summary"]["recommended_platforms"])

      assert "linkedin" in result["decision_gates_summary"]["recommended_platforms"],
             "UI regression: recommended_platforms must include best platform"

      # When all these assertions pass, the UI will render the gates properly
      # without showing "Decision gates not available" fallback message
    end

    test "Builder returns decision gates for X platform (no fallback message scenario)" do
      # Test with X/Twitter platform
      analysis_result = %{
        platform_decision_gates: %{
          primary_platform: :x,
          platform_scores: %{x: 0.89},
          gates: %{
            x: %{
              gate_type: "viral_velocity",
              passes_gate: true,
              gate_pass_probability: 0.89,
              expected_reach_multiplier: 5.2,
              viral_amplification_likely: true
            }
          },
          gates_summary: %{
            best_platform: :x,
            best_platform_probability: 0.89,
            viral_potential_detected: true,
            recommended_platforms: [:x]
          }
        }
      }

      request_params = %{platform: "x"}

      result = Builder.build(analysis_result, request_params)

      # Core regression assertions for X/Twitter
      assert result["decision_gates_available"] == true
      assert result["platform_gates_mode"] == "decision_gates"
      assert result["decision_gates"]["x"] != nil
      assert result["decision_gates"]["x"]["gate_pass_probability"] == 0.89
      assert result["decision_gates_summary"]["best_platform"] == "x"

      # This ensures UI shows X as best platform, not fallback message
    end

    test "Builder sets decision_gates_available=false when no gates (fallback message scenario)" do
      # Test legacy scenario where fallback SHOULD appear
      analysis_result = %{
        platform_gates: %{
          primary_platform: :facebook,
          platform_scores: %{facebook: 0.75},
          gates_passed: [:facebook]
        }
        # No platform_decision_gates
      }

      request_params = %{platform: "facebook"}

      result = Builder.build(analysis_result, request_params)

      # When no decision gates, these should indicate legacy mode
      assert result["decision_gates_available"] == false,
             "Should be false when no real decision gates"

      assert result["platform_gates_mode"] == "legacy",
             "Should show legacy mode when using old platform_gates"

      assert result["decision_gates"] == %{},
             "decision_gates should be empty in legacy mode"

      # This is when UI SHOULD show "Decision gates not available" message
    end
  end
end
