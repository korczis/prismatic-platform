defmodule SparklineWeb.Integration.PlatformDecisionGatesIntegrationTest do
  @moduledoc """
  Comprehensive end-to-end integration tests for Platform Decision Gates feature.
  Tests the complete flow from backend data extraction to UI rendering.
  """

  use SparklineWeb.ConnCase, async: false
  import Phoenix.ConnTest
  import Phoenix.Template, only: [render_to_string: 4]
  import Mox

  # Require TestHelpers to use the macro
  require Sparkline.TestHelpers
  alias Sparkline.TestHelpers
  alias SparklineWeb.DevSparklineConsoleHTML

  @endpoint SparklineWeb.Endpoint

  setup :verify_on_exit!

  describe "Platform Decision Gates - End-to-End Integration" do
    @tag :integration
    test "complete flow: analysis → backend extraction → UI rendering", %{conn: conn} do
      # Step 1: Mock a comprehensive analysis result with Platform Gates data
      mock_analysis_result = build_comprehensive_mock_result()

      # Step 2: Perform analysis request through API
      TestHelpers.with_mocked_analysis mock_analysis_result do
        api_conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{
            "content" => "Revolutionary AI breakthrough announced today!",
            "platform" => "x"
          })

        # Step 3: Verify API response contains Platform Decision Gates
        assert %{
                 "meta" => meta,
                 "analysis" => analysis,
                 "platform_intelligence" => platform_intel
               } = json_response(api_conn, 200)

        # Verify basic response structure
        assert meta["engine_version"]
        assert analysis["decision"] in ["strong_post", "weak_post", "do_not_post"]

        # Step 4: Verify decision_gates field is properly extracted
        assert decision_gates = platform_intel["decision_gates"]
        # x, linkedin, instagram, tiktok
        assert map_size(decision_gates) == 4

        # Verify each platform's gate data
        verify_platform_gate_data(decision_gates["x"], "x")
        verify_platform_gate_data(decision_gates["linkedin"], "linkedin")
        verify_platform_gate_data(decision_gates["instagram"], "instagram")
        verify_platform_gate_data(decision_gates["tiktok"], "tiktok")

        # Step 5: Verify decision_gates_summary field
        assert summary = platform_intel["decision_gates_summary"]
        assert summary["best_platform"] == "x"
        assert summary["best_platform_probability"] == 0.92
        assert summary["average_gate_probability"] == 0.77
        assert summary["viral_potential_detected"] == true
        assert summary["recommended_platforms"] == ["x", "linkedin", "instagram"]

        # Step 6: Test backward compatibility
        # Legacy field exists
        assert platform_intel["gates_passed"]
        # Legacy field exists
        assert platform_intel["platform_scores"]
        # Legacy field exists
        assert platform_intel["optimal_platform"] == "x"
      end

      # Step 7: Test Dev Console UI rendering with the same data
      ui_assigns = %{
        current_user: %{id: 1, email: "test@example.com", workspace: %{id: 1, name: "Test"}},
        credit_balance: 100,
        transactions: [],
        analysis_result: %{
          credits_before: 100,
          credits_used: 1,
          credits_after: 99,
          response: build_ui_response_with_gates()
        }
      }

      html = render_to_string(DevSparklineConsoleHTML, "index", "html", ui_assigns)

      # Step 8: Verify UI renders Platform Decision Gates section
      verify_ui_renders_gates_section(html)
      verify_ui_renders_summary(html)
      verify_ui_renders_detailed_analysis(html)
      verify_ui_renders_recommended_platforms(html)
    end

    @tag :integration
    test "handles missing platform gates gracefully throughout the stack", %{conn: conn} do
      # Mock result without platform_gates
      mock_analysis_result = %{
        confidence: 0.75,
        uncertainty: 0.2,
        epistemic_metadata: %{
          total_signals: 4,
          ignored_signals: 0
        },
        processing_time_ms: 45
      }

      TestHelpers.with_mocked_analysis mock_analysis_result do
        api_conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{
            "content" => "Test content without gates",
            "platform" => "linkedin"
          })

        response = json_response(api_conn, 200)

        assert %{
                 "platform_intelligence" => platform_intel
               } = response

        # Debug output
        IO.inspect(platform_intel, label: "platform_intel")

        # Should have empty decision_gates
        assert platform_intel["decision_gates"] == %{}

        # Should have default summary
        assert summary = platform_intel["decision_gates_summary"]
        IO.inspect(summary, label: "decision_gates_summary")

        # Check that best_platform is nil (not the string "nil")
        assert is_nil(summary["best_platform"]) || summary["best_platform"] == ""
        assert summary["recommended_platforms"] == []

        # Legacy fields should still work
        assert platform_intel["gates_passed"]
      end

      # UI should handle missing gates gracefully
      ui_assigns = %{
        current_user: nil,
        credit_balance: 0,
        transactions: [],
        analysis_result: %{
          credits_before: 100,
          credits_used: 1,
          credits_after: 99,
          response: %{
            "analysis" => %{"decision" => "weak_post"},
            "platform_intelligence" => %{
              "platform" => "linkedin",
              "decision_gates" => %{},
              "decision_gates_summary" => %{
                "best_platform" => nil,
                "recommended_platforms" => []
              }
            }
          }
        }
      }

      html = render_to_string(DevSparklineConsoleHTML, "index", "html", ui_assigns)

      # Should still show Platform Decision Gates section header
      assert html =~ "Platform Decision Gates"
      # But should indicate no data or show N/A values
      assert html =~ "N/A"
    end

    @tag :integration
    test "platform ID normalization works consistently", %{conn: conn} do
      # Mock with atom platform keys (as returned by real PlatformGates module)
      mock_analysis_result = %{
        confidence: 0.8,
        uncertainty: 0.15,
        platform_gates: %{
          platforms: %{
            # Using atoms as keys
            x: %{
              gate_type: :retweet_velocity,
              gate_pass_probability: 0.85
            },
            linkedin: %{
              gate_type: :engagement_ratio,
              gate_pass_probability: 0.75
            },
            instagram: %{
              gate_type: :save_ratio,
              gate_pass_probability: 0.65
            },
            tiktok: %{
              gate_type: :performance_score,
              gate_pass_probability: 0.55
            }
          },
          summary: %{
            # atom
            best_platform: :x,
            # atoms
            recommended_platforms: [:x, :linkedin]
          }
        }
      }

      TestHelpers.with_mocked_analysis mock_analysis_result do
        api_conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{
            "content" => "Test platform normalization"
          })

        assert %{
                 "platform_intelligence" => platform_intel
               } = json_response(api_conn, 200)

        # Verify all platform IDs are strings in JSON output
        decision_gates = platform_intel["decision_gates"]
        assert Map.has_key?(decision_gates, "x")
        assert Map.has_key?(decision_gates, "linkedin")
        assert Map.has_key?(decision_gates, "instagram")
        assert Map.has_key?(decision_gates, "tiktok")

        # Should NOT have atom keys in JSON
        refute Map.has_key?(decision_gates, :x)
        refute Map.has_key?(decision_gates, :linkedin)

        # Summary should also use string IDs
        summary = platform_intel["decision_gates_summary"]
        assert summary["best_platform"] == "x"
        assert summary["recommended_platforms"] == ["x", "linkedin"]
      end
    end

    @tag :integration
    test "handles various edge cases in gate data", %{conn: conn} do
      # Test with edge case values
      mock_analysis_result = %{
        confidence: 0.7,
        platform_gates: %{
          platforms: %{
            x: %{
              gate_type: :retweet_velocity,
              # Zero threshold
              threshold: 0.0,
              # Nil measured value
              measured_value: nil,
              # 100% probability
              gate_pass_probability: 1.0,
              # Very high multiplier
              expected_reach_multiplier: 999.9,
              # Nil boolean
              viral_amplification_likely: nil
            },
            linkedin: %{
              # Missing gate type
              gate_type: nil,
              # Negative threshold (invalid)
              threshold: -0.5,
              # Invalid type
              measured_value: "not_a_number",
              # Invalid probability
              gate_pass_probability: -0.1,
              # Zero multiplier
              expected_reach_multiplier: 0.0
            }
          },
          summary: %{
            # Invalid platform
            best_platform: "invalid_platform",
            # Invalid probability > 1
            best_platform_probability: 1.5,
            # Invalid type
            average_gate_probability: "not_a_number",
            # String instead of boolean
            viral_potential_detected: "yes",
            # Nil instead of list
            recommended_platforms: nil
          }
        }
      }

      TestHelpers.with_mocked_analysis mock_analysis_result do
        api_conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{
            "content" => "Test edge cases"
          })

        # Should still return 200 despite edge cases
        assert %{
                 "platform_intelligence" => platform_intel
               } = json_response(api_conn, 200)

        # Verify system handles edge cases gracefully
        assert decision_gates = platform_intel["decision_gates"]
        assert summary = platform_intel["decision_gates_summary"]

        # Check that invalid values are handled
        x_gate = decision_gates["x"]
        # Valid value preserved
        assert x_gate["gate_pass_probability"] == 1.0

        linkedin_gate = decision_gates["linkedin"]
        # Invalid values should be present but may be transformed
        assert Map.has_key?(linkedin_gate, "threshold")
      end
    end

    @tag :integration
    test "performance: handles large gate data efficiently", %{conn: conn} do
      # Create a large platform_gates structure
      large_platforms =
        for i <- 1..20, into: %{} do
          platform_name = "platform_#{i}" |> String.to_atom()

          gate_data = %{
            gate_type: :generic_gate,
            threshold: :rand.uniform(),
            measured_value: :rand.uniform(),
            gate_pass_probability: :rand.uniform(),
            expected_reach_multiplier: :rand.uniform() * 10,
            viral_amplification_likely: :rand.uniform() > 0.5,
            metadata: %{
              processing_time_us: :rand.uniform(1000),
              confidence: :rand.uniform(),
              signals_used: Enum.random(1..10)
            }
          }

          {platform_name, gate_data}
        end

      mock_analysis_result = %{
        confidence: 0.8,
        platform_gates: %{
          platforms: large_platforms,
          summary: %{
            best_platform: :platform_1,
            best_platform_probability: 0.95,
            average_gate_probability: 0.75,
            viral_potential_detected: true,
            recommended_platforms: [:platform_1, :platform_2, :platform_3]
          }
        }
      }

      # Measure processing time
      start_time = System.monotonic_time(:microsecond)

      TestHelpers.with_mocked_analysis mock_analysis_result do
        api_conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{
            "content" => "Test performance with large data"
          })

        assert %{"platform_intelligence" => platform_intel} = json_response(api_conn, 200)
        assert decision_gates = platform_intel["decision_gates"]
        assert map_size(decision_gates) == 20
      end

      processing_time = System.monotonic_time(:microsecond) - start_time
      processing_time_ms = processing_time / 1000

      # Should complete in reasonable time (< 100ms for processing)
      assert processing_time_ms < 100, "Processing took #{processing_time_ms}ms, expected < 100ms"
    end
  end

  # Helper Functions

  defp build_comprehensive_mock_result do
    %{
      confidence: 0.85,
      uncertainty: 0.12,
      epistemic_metadata: %{
        total_signals: 8,
        ignored_signals: 1,
        confidence_sources: ["content_analysis", "platform_gates", "temporal_analysis"]
      },
      platform_gates: %{
        platforms: %{
          x: %{
            gate_type: :retweet_velocity,
            threshold: 0.01,
            measured_value: 0.035,
            gate_pass_probability: 0.92,
            expected_reach_multiplier: 4.5,
            viral_amplification_likely: true,
            metadata: %{
              algorithm_version: "2024.1",
              confidence_level: "high"
            }
          },
          linkedin: %{
            gate_type: :engagement_ratio,
            threshold: 0.02,
            measured_value: 0.028,
            gate_pass_probability: 0.78,
            expected_reach_multiplier: 2.3,
            professional_resonance: true,
            metadata: %{
              algorithm_version: "2024.1",
              confidence_level: "medium"
            }
          },
          instagram: %{
            gate_type: :early_engagement_window,
            threshold: 0.05,
            measured_value: 0.062,
            gate_pass_probability: 0.71,
            expected_reach_multiplier: 3.1,
            explore_page_potential: true,
            metadata: %{
              algorithm_version: "2024.1",
              confidence_level: "medium"
            }
          },
          tiktok: %{
            gate_type: :performance_score,
            view_threshold: 1000,
            measured_views: 1250,
            gate_pass_probability: 0.65,
            expected_reach_multiplier: 7.2,
            delayed_viral_potential: true,
            metadata: %{
              algorithm_version: "2024.1",
              confidence_level: "low"
            }
          }
        },
        summary: %{
          best_platform: :x,
          best_platform_probability: 0.92,
          average_gate_probability: 0.77,
          viral_potential_detected: true,
          recommended_platforms: [:x, :linkedin, :instagram],
          analysis_timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
        },
        metadata: %{
          gate_models_version: "1.0.0",
          processing_time_us: 2345,
          platforms_analyzed: 4
        },
        # Legacy fields for backward compatibility
        primary_platform: "x",
        platform_scores: %{
          "x" => 0.92,
          "linkedin" => 0.78,
          "instagram" => 0.71,
          "tiktok" => 0.65
        }
      },
      processing_time_ms: 65
    }
  end

  defp build_ui_response_with_gates do
    %{
      "analysis" => %{
        "epistemic_confidence" => 0.85,
        "performance_score" => 0.82,
        "decision" => "strong_post",
        "epistemic_status" => "high_confidence"
      },
      "platform_intelligence" => %{
        "platform" => "x",
        "optimal_platform" => "x",
        # Legacy field
        "gates_passed" => 3,
        # Legacy field
        "platform_scores" => %{
          "x" => 0.92,
          "linkedin" => 0.78,
          "instagram" => 0.71,
          "tiktok" => 0.65
        },
        "decision_gates" => %{
          "x" => %{
            "gate_type" => "retweet_velocity",
            "threshold" => 0.01,
            "measured_value" => 0.035,
            "gate_pass_probability" => 0.92,
            "expected_reach_multiplier" => 4.5,
            "viral_amplification_likely" => true
          },
          "linkedin" => %{
            "gate_type" => "engagement_ratio",
            "threshold" => 0.02,
            "measured_value" => 0.028,
            "gate_pass_probability" => 0.78,
            "expected_reach_multiplier" => 2.3,
            "professional_resonance" => true
          },
          "instagram" => %{
            "gate_type" => "early_engagement_window",
            "threshold" => 0.05,
            "measured_value" => 0.062,
            "gate_pass_probability" => 0.71,
            "expected_reach_multiplier" => 3.1,
            "explore_page_potential" => true
          },
          "tiktok" => %{
            "gate_type" => "performance_score",
            "view_threshold" => 1000,
            "measured_views" => 1250,
            "gate_pass_probability" => 0.65,
            "expected_reach_multiplier" => 7.2,
            "delayed_viral_potential" => true
          }
        },
        "decision_gates_summary" => %{
          "best_platform" => "x",
          "best_platform_probability" => 0.92,
          "average_gate_probability" => 0.77,
          "viral_potential_detected" => true,
          "recommended_platforms" => ["x", "linkedin", "instagram"]
        }
      }
    }
  end

  defp verify_platform_gate_data(gate_data, platform) do
    assert is_map(gate_data), "Gate data for #{platform} should be a map"

    # Common fields
    assert Map.has_key?(gate_data, "gate_type"), "#{platform} should have gate_type"
    assert Map.has_key?(gate_data, "gate_pass_probability"), "#{platform} should have probability"

    assert Map.has_key?(gate_data, "expected_reach_multiplier"),
           "#{platform} should have multiplier"

    # Verify probability is in valid range
    prob = gate_data["gate_pass_probability"]

    assert is_number(prob) and prob >= 0 and prob <= 1,
           "#{platform} probability should be between 0 and 1, got #{inspect(prob)}"

    # Verify multiplier is positive
    multiplier = gate_data["expected_reach_multiplier"]

    assert is_number(multiplier) and multiplier > 0,
           "#{platform} multiplier should be positive, got #{inspect(multiplier)}"
  end

  defp verify_ui_renders_gates_section(html) do
    assert html =~ "Platform Decision Gates", "Should render section title"
    # The section is wrapped in a gradient background div
    assert html =~ "bg-gradient-to-br from-indigo-50 to-purple-50",
           "Should have gradient background"
  end

  defp verify_ui_renders_summary(html) do
    # Summary metrics
    assert html =~ "Best Platform", "Should show best platform label"
    assert html =~ "92%", "Should show best platform probability"
    assert html =~ "Avg Gate Pass", "Should show average label"
    assert html =~ "77%", "Should show average probability"
    assert html =~ "Viral Potential", "Should show viral potential label"
    assert html =~ "Detected", "Should show viral potential status"
  end

  defp verify_ui_renders_detailed_analysis(html) do
    # Detailed gate analysis table
    assert html =~ "View Detailed Gate Analysis", "Should have expandable section"
    assert html =~ "Gate Type", "Should have gate type column"
    assert html =~ "Threshold", "Should have threshold column"
    assert html =~ "Measured", "Should have measured value column"
    assert html =~ "Probability", "Should have probability column"
    assert html =~ "Reach", "Should have reach multiplier column"

    # Specific gate types
    assert html =~ "Retweet Velocity", "Should show X gate type"
    assert html =~ "Engagement Ratio", "Should show LinkedIn gate type"
    assert html =~ "Early Engagement Window", "Should show Instagram gate type"
    assert html =~ "Performance Score", "Should show TikTok gate type"

    # Values
    assert html =~ "4.5×", "Should show X reach multiplier"
    assert html =~ "2.3×", "Should show LinkedIn reach multiplier"
    assert html =~ "Viral Amplification Likely", "Should show viral indicator"
  end

  defp verify_ui_renders_recommended_platforms(html) do
    assert html =~ "Recommended", "Should show recommended label"
    assert html =~ "linkedin", "Should show LinkedIn as recommended"
    assert html =~ "instagram", "Should show Instagram as recommended"
  end
end
