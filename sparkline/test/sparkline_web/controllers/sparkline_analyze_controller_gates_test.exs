defmodule SparklineWeb.SparklineAnalyzeControllerGatesTest do
  use SparklineWeb.ConnCase, async: false
  import Phoenix.ConnTest
  import Mox
  import SparklineWeb.SparklineApiTestHelpers

  # Require TestHelpers to use the macro
  require Sparkline.TestHelpers
  alias Sparkline.TestHelpers

  @endpoint SparklineWeb.Endpoint

  setup :verify_on_exit!

  setup %{conn: conn} do
    # Set up authenticated connection with API key
    conn = setup_authenticated_conn(conn, credits: 100)
    {:ok, conn: conn}
  end

  describe "platform decision gates exposure" do
    test "includes real decision_gates and decision_gates_summary fields", %{conn: conn} do
      # Mock the CORE analysis to return platform gates data
      mock_analysis_result = %{
        # Standard fields
        confidence: 0.8,
        uncertainty: 0.15,
        epistemic_metadata: %{
          total_signals: 5,
          ignored_signals: 0
        },

        # Platform gates data from PlatformGates.evaluate_gates/2
        platform_gates: %{
          # Real gate evaluation results
          platforms: %{
            x: %{
              gate_type: :retweet_velocity,
              threshold: 0.01,
              measured_value: 0.025,
              gate_pass_probability: 0.85,
              expected_reach_multiplier: 3.2,
              viral_amplification_likely: true
            },
            linkedin: %{
              gate_type: :engagement_ratio,
              threshold: 0.02,
              measured_value: 0.018,
              gate_pass_probability: 0.72,
              expected_reach_multiplier: 1.8,
              professional_resonance: true
            },
            instagram: %{
              gate_type: :early_engagement_window,
              threshold: 0.05,
              measured_value: 0.04,
              gate_pass_probability: 0.65,
              expected_reach_multiplier: 2.1,
              explore_page_potential: false
            },
            tiktok: %{
              gate_type: :performance_score,
              view_threshold: 1000,
              measured_views: 800,
              gate_pass_probability: 0.55,
              expected_reach_multiplier: 5.0,
              delayed_viral_potential: true
            }
          },

          # Summary data
          summary: %{
            best_platform: :x,
            best_platform_probability: 0.85,
            average_gate_probability: 0.69,
            viral_potential_detected: true,
            recommended_platforms: [:x, :linkedin]
          },

          # Metadata
          metadata: %{
            gate_models_version: "1.0.0",
            processing_time_us: 1234
          },

          # Legacy fields for backward compatibility
          primary_platform: "x",
          platform_scores: %{
            "x" => 0.85,
            "linkedin" => 0.72,
            "instagram" => 0.65,
            "tiktok" => 0.55
          }
        },
        processing_time_ms: 50
      }

      # Set up mock
      TestHelpers.with_mocked_analysis mock_analysis_result do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{
            "content" => "Test content for platform gates",
            "platform" => "x"
          })

        assert %{
                 "meta" => meta,
                 "analysis" => analysis,
                 "platform_intelligence" => platform_intel
               } = json_response(conn, 200)

        # Verify basic response structure
        assert meta["engine_version"]
        assert analysis["decision"] in ["strong_post", "weak_post", "do_not_post"]

        # Verify NEW decision_gates field contains real gate data
        assert decision_gates = platform_intel["decision_gates"]

        # Check X/Twitter gate data
        assert x_gate = decision_gates["x"]
        assert x_gate["gate_type"] == "retweet_velocity"
        assert x_gate["threshold"] == 0.01
        assert x_gate["measured_value"] == 0.025
        assert x_gate["gate_pass_probability"] == 0.85
        assert x_gate["expected_reach_multiplier"] == 3.2
        assert x_gate["viral_amplification_likely"] == true

        # Check LinkedIn gate data
        assert linkedin_gate = decision_gates["linkedin"]
        assert linkedin_gate["gate_type"] == "engagement_ratio"
        assert linkedin_gate["gate_pass_probability"] == 0.72

        # Check Instagram gate data
        assert instagram_gate = decision_gates["instagram"]
        assert instagram_gate["gate_type"] == "early_engagement_window"
        assert instagram_gate["explore_page_potential"] == false

        # Check TikTok gate data
        assert tiktok_gate = decision_gates["tiktok"]
        assert tiktok_gate["gate_type"] == "performance_score"
        assert tiktok_gate["delayed_viral_potential"] == true

        # Verify NEW decision_gates_summary field
        assert summary = platform_intel["decision_gates_summary"]
        assert summary["best_platform"] == "x"
        assert summary["best_platform_probability"] == 0.85
        assert summary["average_gate_probability"] == 0.69
        assert summary["viral_potential_detected"] == true
        assert summary["recommended_platforms"] == ["x", "linkedin"]

        # Verify legacy fields still exist for backward compatibility
        # Legacy fake threshold-based gates
        assert platform_intel["gates_passed"]
        assert platform_intel["platform_scores"]
        assert platform_intel["optimal_platform"]
      end
    end

    test "handles missing platform gates gracefully", %{conn: conn} do
      # Mock result with no platform_gates
      mock_analysis_result = %{
        confidence: 0.7,
        uncertainty: 0.2,
        epistemic_metadata: %{
          total_signals: 3,
          ignored_signals: 1
        },
        # No platform_gates key
        processing_time_ms: 30
      }

      TestHelpers.with_mocked_analysis mock_analysis_result do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{
            "content" => "Test content without gates",
            "platform" => "linkedin"
          })

        assert %{
                 "platform_intelligence" => platform_intel
               } = json_response(conn, 200)

        # Should have empty decision_gates and default summary
        assert platform_intel["decision_gates"] == %{}

        assert summary = platform_intel["decision_gates_summary"]
        assert is_nil(summary["best_platform"])
        assert is_nil(summary["best_platform_probability"])
        assert is_nil(summary["average_gate_probability"])
        assert is_nil(summary["viral_potential_detected"])
        assert summary["recommended_platforms"] == []
      end
    end

    test "normalizes platform IDs from atoms to strings", %{conn: conn} do
      # Mock with atom platform keys (as returned by PlatformGates)
      mock_analysis_result = %{
        confidence: 0.75,
        uncertainty: 0.18,
        platform_gates: %{
          platforms: %{
            # Using atoms as keys (like the real implementation)
            x: %{gate_pass_probability: 0.8},
            linkedin: %{gate_pass_probability: 0.7},
            instagram: %{gate_pass_probability: 0.6},
            tiktok: %{gate_pass_probability: 0.5}
          },
          summary: %{
            # Using atoms
            best_platform: :linkedin,
            recommended_platforms: [:linkedin, :x, :instagram]
          }
        }
      }

      TestHelpers.with_mocked_analysis mock_analysis_result do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{
            "content" => "Test platform ID normalization"
          })

        assert %{
                 "platform_intelligence" => platform_intel
               } = json_response(conn, 200)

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
        assert summary["best_platform"] == "linkedin"
        assert summary["recommended_platforms"] == ["linkedin", "x", "instagram"]
      end
    end
  end
end
