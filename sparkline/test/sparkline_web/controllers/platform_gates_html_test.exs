defmodule SparklineWeb.PlatformGatesHTMLTest do
  use SparklineWeb.ConnCase, async: true
  import Phoenix.Template, only: [render_to_string: 4]

  alias SparklineWeb.DevSparklineConsoleHTML

  @moduledoc """
  Unit tests for the Platform Decision Gates rendering in the dev console template.
  """

  defp get_csrf_token, do: "test-token"

  describe "Platform Decision Gates HTML rendering" do
    test "renders decision gates section with full data" do
      assigns = %{
        current_user: %{id: 1, email: "test@example.com", workspace: %{id: 1, name: "Test"}},
        credit_balance: 99,
        transactions: [],
        analysis_result: %{
          credits_before: 100,
          credits_used: 1,
          credits_after: 99,
          response: %{
            "analysis" => %{
              "epistemic_confidence" => 0.92,
              "performance_score" => 0.85,
              "decision" => "strong_post",
              "epistemic_status" => "high_confidence"
            },
            "platform_intelligence" => %{
              "platform" => "x",
              "optimal_platform" => "linkedin",
              "decision_gates" => %{
                "x" => %{
                  "gate_type" => "retweet_velocity",
                  "threshold" => 0.01,
                  "measured_value" => 0.0234,
                  "passes_gate" => true,
                  "gate_pass_probability" => 0.87,
                  "viral_amplification_likely" => true,
                  "expected_reach_multiplier" => 5.0,
                  "notes" => "X algorithm heavily weights retweet velocity"
                },
                "linkedin" => %{
                  "gate_type" => "engagement_ratio",
                  "threshold" => 0.02,
                  "measured_value" => 0.0156,
                  "passes_gate" => false,
                  "gate_pass_probability" => 0.62,
                  "viral_amplification_likely" => false,
                  "expected_reach_multiplier" => 1.5
                },
                "instagram" => %{
                  "gate_type" => "save_ratio",
                  "threshold" => 0.005,
                  "measured_value" => 0.0078,
                  "passes_gate" => true,
                  "gate_pass_probability" => 0.74,
                  "viral_amplification_likely" => false,
                  "expected_reach_multiplier" => 2.3
                }
              },
              "decision_gates_summary" => %{
                "best_platform" => "x",
                "best_platform_probability" => 0.87,
                "average_gate_probability" => 0.743,
                "viral_potential_detected" => true,
                "recommended_platforms" => ["x", "instagram"]
              }
            }
          }
        }
      }

      html = render_to_string(DevSparklineConsoleHTML, "index", "html", assigns)

      # Check for main section
      assert html =~ "Platform Decision Gates"

      # Check for summary section
      assert html =~ "Best Platform"
      # Uppercase platform name
      assert html =~ "X"
      # Best platform probability
      assert html =~ "87%"
      assert html =~ "Avg Gate Pass"
      # Average probability (rounded)
      assert html =~ "74%"
      assert html =~ "Viral Potential"
      assert html =~ "Detected"

      # Check for recommended platforms
      assert html =~ "Recommended"
      assert html =~ "instagram"

      # Check for detailed gate analysis
      assert html =~ "View Detailed Gate Analysis"
      assert html =~ "Gate Type"
      assert html =~ "Threshold"
      assert html =~ "Measured"
      assert html =~ "Status"
      assert html =~ "Probability"
      assert html =~ "Reach"

      # Check for specific gate data
      assert html =~ "Retweet Velocity"
      assert html =~ "0.0234"
      assert html =~ "Pass"
      assert html =~ "5.0×"
      assert html =~ "Viral Amplification Likely"

      # Check for LinkedIn data
      assert html =~ "Engagement Ratio"
      assert html =~ "0.0156"
      assert html =~ "Fail"
      assert html =~ "62%"

      # Check for Instagram data
      assert html =~ "Save Ratio"
      assert html =~ "0.0078"
      assert html =~ "74%"
      assert html =~ "2.3×"
    end

    test "does not render gates section when data is missing" do
      assigns = %{
        current_user: %{id: 1, email: "test@example.com", workspace: %{id: 1, name: "Test"}},
        credit_balance: 99,
        transactions: [],
        analysis_result: %{
          credits_before: 100,
          credits_used: 1,
          credits_after: 99,
          response: %{
            "analysis" => %{
              "epistemic_confidence" => 0.92,
              "performance_score" => 0.85
            },
            "platform_intelligence" => %{
              "platform" => "x",
              "optimal_platform" => "linkedin"
              # No decision_gates or decision_gates_summary
            }
          }
        }
      }

      html = render_to_string(DevSparklineConsoleHTML, "index", "html", assigns)

      # Should not show Platform Decision Gates section when no gates data
      # The section only renders if either decision_gates or decision_gates_summary exists
      refute html =~ "View Detailed Gate Analysis"
      refute html =~ "Gate Type"
      refute html =~ "Best Platform"

      # Should still show basic platform intelligence
      assert html =~ "Platform:"
      assert html =~ "Optimal Platform:"
    end

    test "handles nil values gracefully" do
      assigns = %{
        current_user: %{id: 1, email: "test@example.com", workspace: %{id: 1, name: "Test"}},
        credit_balance: 99,
        transactions: [],
        analysis_result: %{
          credits_before: 100,
          credits_used: 1,
          credits_after: 99,
          response: %{
            "platform_intelligence" => %{
              "platform" => "x",
              "optimal_platform" => "linkedin",
              "decision_gates" => %{
                "x" => %{
                  "gate_type" => nil,
                  "threshold" => nil,
                  "measured_value" => 0.0234,
                  "passes_gate" => true,
                  "gate_pass_probability" => nil,
                  "viral_amplification_likely" => false,
                  "expected_reach_multiplier" => nil
                }
              },
              "decision_gates_summary" => %{
                "best_platform" => nil,
                "best_platform_probability" => nil,
                "average_gate_probability" => nil,
                "viral_potential_detected" => false,
                "recommended_platforms" => []
              }
            }
          }
        }
      }

      html = render_to_string(DevSparklineConsoleHTML, "index", "html", assigns)

      # Check section renders despite nil values
      assert html =~ "Platform Decision Gates"

      # Check nil handling
      # For nil best_platform
      assert html =~ "N/A"
      # For nil gate_type
      assert html =~ "Unknown"
      # For nil threshold/multiplier
      assert html =~ "—"
    end

    test "formats percentage values correctly" do
      assigns = %{
        current_user: nil,
        credit_balance: 0,
        transactions: [],
        analysis_result: %{
          credits_before: 100,
          credits_used: 1,
          credits_after: 99,
          response: %{
            "platform_intelligence" => %{
              "decision_gates_summary" => %{
                "best_platform" => "tiktok",
                "best_platform_probability" => 0.999,
                "average_gate_probability" => 0.333,
                "viral_potential_detected" => false,
                "recommended_platforms" => []
              }
            }
          }
        }
      }

      html = render_to_string(DevSparklineConsoleHTML, "index", "html", assigns)

      # Check percentage formatting
      # 0.999 rounds to 100%
      assert html =~ "100%"
      # 0.333 rounds to 33%
      assert html =~ "33%"
    end
  end
end
