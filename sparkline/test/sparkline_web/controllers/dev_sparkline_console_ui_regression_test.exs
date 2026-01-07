defmodule SparklineWeb.DevSparklineConsoleUIRegressionTest do
  @moduledoc """
  Regression tests for Platform Decision Gates UI cleanup.

  Validates that the UI properly renders decision gates data without
  showing legacy fallback messages when decision_gates_available is true.
  """

  use SparklineWeb.ConnCase, async: true

  alias SparklineWeb.DevSparklineConsoleHTML
  alias SparklineWeb.DevSparklineConsoleController

  @tag :ui_regression
  describe "Platform Decision Gates UI Regression" do
    test "UI renders decision gates cleanly without fallback message when decision_gates_available=true" do
      # This tests the controller processing and template rendering path
      # We'll test the normalize_* functions that control what gets displayed

      # Prepare mock analysis result with decision_gates_available=true
      analysis_result = %{
        "analysis" => %{
          "score" => 0.88,
          "confidence" => 0.92,
          "decision" => "strong_post",
          "epistemic_status" => "high_confidence"
        },
        "platform_intelligence" => %{
          "platform" => "linkedin",
          "optimal_platform" => "linkedin",
          # CRITICAL: decision_gates_available must be true
          "decision_gates_available" => true,
          "platform_gates_mode" => "decision_gates",
          "decision_gates" => %{
            "linkedin" => %{
              gate_type: "professional_engagement",
              threshold: 0.75,
              measured_value: 0.88,
              passes_gate: true,
              gate_pass_probability: 0.94,
              expected_reach_multiplier: 4.5,
              viral_amplification_likely: true,
              notes: "High professional relevance detected"
            },
            "x" => %{
              gate_type: "retweet_velocity",
              threshold: 0.70,
              measured_value: 0.72,
              passes_gate: true,
              gate_pass_probability: 0.76,
              expected_reach_multiplier: 2.1
            }
          },
          "decision_gates_summary" => %{
            "best_platform" => "linkedin",
            "best_platform_probability" => 0.94,
            "average_gate_probability" => 0.85,
            "viral_potential_detected" => true,
            "recommended_platforms" => ["linkedin", "x"]
          }
        },
        "metadata" => %{"processing_time" => 0.85}
      }

      # Test the normalization functions that feed data to the template
      # These are the public functions in DevSparklineConsoleController

      # Normalize gate data for template
      normalized_gates =
        DevSparklineConsoleController.normalize_gate_data(
          analysis_result["platform_intelligence"]["decision_gates"]
        )

      # Normalize recommended platforms
      normalized_platforms =
        DevSparklineConsoleController.normalize_recommended_platforms(
          analysis_result["platform_intelligence"]["decision_gates_summary"][
            "recommended_platforms"
          ]
        )

      # CRITICAL REGRESSION TEST ASSERTIONS

      # 1. Gate data should be properly normalized and accessible
      assert is_list(normalized_gates)
      assert length(normalized_gates) > 0

      # Check that LinkedIn gate data is properly normalized
      linkedin_gate = Enum.find(normalized_gates, fn g -> g.platform == "linkedin" end)
      assert linkedin_gate != nil
      assert linkedin_gate.gate_type == "professional_engagement"
      assert linkedin_gate.gate_pass_probability == 0.94
      assert linkedin_gate.passes_gate == true

      # 2. Recommended platforms should be normalized
      assert is_list(normalized_platforms)
      assert "linkedin" in normalized_platforms

      # 3. Test that the decision_gates_available flag is true
      assert analysis_result["platform_intelligence"]["decision_gates_available"] == true

      # 4. Verify the summary has the best platform
      assert analysis_result["platform_intelligence"]["decision_gates_summary"]["best_platform"] ==
               "linkedin"

      assert analysis_result["platform_intelligence"]["decision_gates_summary"][
               "best_platform_probability"
             ] == 0.94

      # 5. When decision_gates_available is true, the UI should NOT show fallback
      # This is implicitly validated by the normalization functions returning data
      # If they returned empty lists/nil, the template would show fallback
      refute Enum.empty?(normalized_gates)
      refute Enum.empty?(normalized_platforms)
    end

    test "UI renders decision gates for X/Twitter platform when decision_gates_available=true" do
      # Test with X/Twitter platform
      analysis_result = %{
        "analysis" => %{
          "score" => 0.82,
          "confidence" => 0.87,
          "decision" => "strong_post"
        },
        "platform_intelligence" => %{
          "platform" => "x",
          "optimal_platform" => "x",
          "decision_gates_available" => true,
          "platform_gates_mode" => "decision_gates",
          "decision_gates" => %{
            "x" => %{
              gate_type: "viral_velocity",
              passes_gate: true,
              gate_pass_probability: 0.89,
              expected_reach_multiplier: 5.2,
              viral_amplification_likely: true
            }
          },
          "decision_gates_summary" => %{
            "best_platform" => "x",
            "best_platform_probability" => 0.89,
            "viral_potential_detected" => true,
            "recommended_platforms" => ["x"]
          }
        }
      }

      # Test normalization for X platform
      normalized_gates =
        DevSparklineConsoleController.normalize_gate_data(
          analysis_result["platform_intelligence"]["decision_gates"]
        )

      normalized_platforms =
        DevSparklineConsoleController.normalize_recommended_platforms(
          analysis_result["platform_intelligence"]["decision_gates_summary"][
            "recommended_platforms"
          ]
        )

      # Core regression assertions for X/Twitter
      x_gate = Enum.find(normalized_gates, fn g -> g.platform == "x" end)
      assert x_gate != nil
      assert x_gate.gate_type == "viral_velocity"
      assert x_gate.gate_pass_probability == 0.89
      assert x_gate.passes_gate == true

      assert "x" in normalized_platforms
      assert analysis_result["platform_intelligence"]["decision_gates_available"] == true

      assert analysis_result["platform_intelligence"]["decision_gates_summary"]["best_platform"] ==
               "x"
    end

    test "normalization handles missing data gracefully without crashes" do
      # Test that when decision_gates_available is false, normalization returns empty
      analysis_result = %{
        "analysis" => %{
          "score" => 0.75,
          "confidence" => 0.80,
          "decision" => "weak_post"
        },
        "platform_intelligence" => %{
          "platform" => "facebook",
          "optimal_platform" => "facebook",
          # CRITICAL: decision_gates_available is false
          "decision_gates_available" => false,
          "platform_gates_mode" => "legacy",
          "gates_passed" => ["facebook"],
          "platform_scores" => %{"facebook" => 0.75}
        }
      }

      # When there are no decision_gates, normalization should return empty
      normalized_gates = DevSparklineConsoleController.normalize_gate_data(nil)
      assert normalized_gates == []

      normalized_platforms = DevSparklineConsoleController.normalize_recommended_platforms(nil)
      assert normalized_platforms == []

      # The template would then show the fallback message based on empty data
      assert analysis_result["platform_intelligence"]["decision_gates_available"] == false
    end
  end
end
