defmodule SparklineWeb.DevSparklineConsoleGatesTemplateTest do
  @moduledoc """
  Template rendering tests for Platform Decision Gates section in DevSparklineConsole.

  Test Coverage:
  - Platform Decision Gates section renders correctly
  - Summary display formatting with percentages
  - Detailed gate table rendering
  - Expand/collapse behavior
  - Edge cases with missing data
  """

  use SparklineWeb.ConnCase, async: true

  alias Sparkline.Auth
  alias Sparkline.Billing.CreditLedger
  alias Sparkline.Workspace

  @moduletag :dev_console

  describe "Platform Decision Gates section rendering" do
    setup [:create_user_with_workspace_and_credits]

    test "renders Platform Decision Gates section with complete data", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      # Mock analyzer result with platform gates
      mock_result = create_gates_analysis_result()

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      # Submit analysis
      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Test content for gates"
        })

      html = html_response(conn, 200)

      # Verify Platform Decision Gates section exists
      assert html =~ "Platform Decision Gates"
      assert html =~ "bg-gradient-to-r from-purple-500 to-pink-500"

      # Verify summary display
      assert html =~ "Best Platform:"
      assert html =~ "X/Twitter"
      # best_platform_probability
      assert html =~ "88%"
      assert html =~ "Viral Potential:"
      assert html =~ "✓ Detected"
      assert html =~ "Average Gate Probability:"
      # average_gate_probability
      assert html =~ "74%"

      # Verify recommended platforms
      assert html =~ "Recommended:"
      assert html =~ "x, linkedin, tiktok"

      # Verify detailed gates table headers
      assert html =~ "Platform"
      assert html =~ "Gate Type"
      assert html =~ "Pass Probability"
      assert html =~ "Reach Multiplier"

      # Verify gate data rows
      assert html =~ "Retweet Velocity"
      assert html =~ "3.5×"
      assert html =~ "Engagement Ratio"
      assert html =~ "2.1×"
    end

    test "renders empty state when no platform gates data", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      # Mock result without platform gates
      mock_result = %{
        "analysis" => %{
          "score" => 0.7,
          "confidence" => 0.8,
          "decision" => "strong_post"
        },
        "platform_intelligence" => %{
          "platform" => "linkedin",
          "decision_gates" => %{},
          "decision_gates_summary" => %{
            "best_platform" => nil,
            "recommended_platforms" => []
          }
        }
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "linkedin",
          content: "Test without gates"
        })

      html = html_response(conn, 200)

      # Section should still exist
      assert html =~ "Platform Decision Gates"

      # Should show empty state indicators
      # em dash for missing values
      assert html =~ "—"
      assert html =~ "No platform gates data available"
    end

    test "handles partial gate data gracefully", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      # Mock result with partial data
      mock_result = %{
        "analysis" => %{
          "score" => 0.75,
          "confidence" => 0.85,
          "decision" => "strong_post"
        },
        "platform_intelligence" => %{
          "decision_gates" => %{
            "x" => %{
              "gate_type" => "retweet_velocity",
              "gate_pass_probability" => 0.9
              # Missing other fields
            }
          },
          "decision_gates_summary" => %{
            "best_platform" => "x",
            "best_platform_probability" => nil,
            "recommended_platforms" => ["x"]
          }
        }
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Partial data test"
        })

      html = html_response(conn, 200)

      # Should render what's available
      assert html =~ "X/Twitter"
      # gate_pass_probability
      assert html =~ "90%"

      # Should show em dash for missing values
      # for missing multiplier
      assert html =~ "—"
    end

    test "formats gate types with proper capitalization", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      mock_result = %{
        "analysis" => %{
          "score" => 0.8,
          "confidence" => 0.9,
          "decision" => "strong_post"
        },
        "platform_intelligence" => %{
          "decision_gates" => %{
            "x" => %{"gate_type" => "retweet_velocity", "gate_pass_probability" => 0.85},
            "linkedin" => %{"gate_type" => "engagement_ratio", "gate_pass_probability" => 0.75},
            "instagram" => %{
              "gate_type" => "early_engagement_window",
              "gate_pass_probability" => 0.65
            },
            "tiktok" => %{"gate_type" => "performance_score", "gate_pass_probability" => 0.55}
          },
          "decision_gates_summary" => %{}
        }
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Gate types test"
        })

      html = html_response(conn, 200)

      # Verify proper formatting of gate types
      assert html =~ "Retweet Velocity"
      assert html =~ "Engagement Ratio"
      assert html =~ "Early Engagement Window"
      assert html =~ "Performance Score"
    end

    test "displays platform-specific features correctly", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      mock_result = %{
        "analysis" => %{
          "score" => 0.9,
          "confidence" => 0.95,
          "decision" => "strong_post"
        },
        "platform_intelligence" => %{
          "decision_gates" => %{
            "x" => %{
              "gate_type" => "retweet_velocity",
              "gate_pass_probability" => 0.92,
              "viral_amplification_likely" => true
            },
            "linkedin" => %{
              "gate_type" => "engagement_ratio",
              "gate_pass_probability" => 0.78,
              "professional_resonance" => true,
              "thought_leader_potential" => true
            },
            "instagram" => %{
              "gate_type" => "early_engagement_window",
              "gate_pass_probability" => 0.68,
              "explore_page_potential" => false
            },
            "tiktok" => %{
              "gate_type" => "performance_score",
              "gate_pass_probability" => 0.72,
              "delayed_viral_potential" => true,
              "fyp_likelihood" => 0.65
            }
          },
          "decision_gates_summary" => %{
            "viral_potential_detected" => true
          }
        }
      }

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "linkedin",
          content: "Platform features test"
        })

      html = html_response(conn, 200)

      # Should display platform-specific indicators
      assert html =~ "viral_amplification_likely"
      assert html =~ "professional_resonance"
      assert html =~ "thought_leader_potential"
      assert html =~ "explore_page_potential"
      assert html =~ "delayed_viral_potential"
      assert html =~ "fyp_likelihood"
    end
  end

  describe "expand/collapse behavior" do
    setup [:create_user_with_workspace_and_credits]

    test "gates section uses collapsible component", %{conn: conn, user: user} do
      # Login
      conn =
        post(conn, ~p"/dev/sparkline_console/login", %{
          email: user.email,
          password: "password123"
        })

      mock_result = create_gates_analysis_result()

      Sparkline.Mocks.expect(Sparkline.Analysis.Analyzer, :analyze, fn _analysis ->
        mock_result
      end)

      conn =
        post(conn, ~p"/dev/sparkline_console/analyze", %{
          platform: "x",
          content: "Collapse test"
        })

      html = html_response(conn, 200)

      # Should have Alpine.js collapse directives
      assert html =~ "x-data=\"{ open: false }\""
      assert html =~ "x-show=\"open\""
      assert html =~ "@click=\"open = !open\""

      # Should have chevron icon for expand/collapse
      assert html =~ "transform"
      assert html =~ "rotate-180"
    end
  end

  # Helper functions

  defp create_user_with_workspace_and_credits(_) do
    user = Auth.create_test_user!()
    workspace = Workspace.create_for_user!(user, "Test Workspace")
    CreditLedger.grant_credits(workspace.id, 100.0, "test")
    {:ok, user: user, workspace: workspace, conn: build_conn()}
  end

  defp create_gates_analysis_result do
    %{
      "analysis" => %{
        "score" => 0.85,
        "confidence" => 0.9,
        "decision" => "strong_post",
        "epistemic_status" => "high_confidence"
      },
      "platform_intelligence" => %{
        "platform" => "x",
        "decision_gates" => %{
          "x" => %{
            "gate_type" => "retweet_velocity",
            "threshold" => 0.01,
            "measured_value" => 0.03,
            "gate_pass_probability" => 0.88,
            "expected_reach_multiplier" => 3.5,
            "viral_amplification_likely" => true
          },
          "linkedin" => %{
            "gate_type" => "engagement_ratio",
            "threshold" => 0.02,
            "measured_value" => 0.025,
            "gate_pass_probability" => 0.76,
            "expected_reach_multiplier" => 2.1,
            "professional_resonance" => true
          },
          "instagram" => %{
            "gate_type" => "early_engagement_window",
            "threshold" => 0.05,
            "measured_value" => 0.035,
            "gate_pass_probability" => 0.62,
            "expected_reach_multiplier" => 1.8,
            "explore_page_potential" => false
          },
          "tiktok" => %{
            "gate_type" => "performance_score",
            "view_threshold" => 1000,
            "measured_views" => 1200,
            "gate_pass_probability" => 0.70,
            "expected_reach_multiplier" => 8.0,
            "delayed_viral_potential" => true
          }
        },
        "decision_gates_summary" => %{
          "best_platform" => "x",
          "best_platform_probability" => 0.88,
          "average_gate_probability" => 0.74,
          "viral_potential_detected" => true,
          "recommended_platforms" => ["x", "linkedin", "tiktok"],
          "confidence_explanation" => "Strong signals across multiple platforms"
        },
        # Legacy fields
        "gates_passed" => ["timing", "length", "engagement"],
        "platform_scores" => %{
          "x" => 0.88,
          "linkedin" => 0.76,
          "instagram" => 0.62,
          "tiktok" => 0.70
        },
        "optimal_platform" => "x"
      },
      "metadata" => %{
        "processing_time" => 75
      }
    }
  end
end
