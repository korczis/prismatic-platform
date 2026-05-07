defmodule SparklineWeb.SparklineAnalyzeControllerComprehensiveTest do
  @moduledoc """
  Comprehensive test coverage for Platform Decision Gates in SparklineAnalyzeController.

  Test Coverage:
  - Decision gates extraction from platform_gates
  - Decision gates summary with all fields
  - Platform ID normalization (atoms → strings)
  - Nil/missing data handling
  - Edge cases and error scenarios
  """

  use SparklineWeb.ConnCase, async: true
  import Phoenix.ConnTest
  import Mox
  import SparklineWeb.SparklineApiTestHelpers

  require Sparkline.TestHelpers
  alias Sparkline.TestHelpers

  @endpoint SparklineWeb.Endpoint

  setup :verify_on_exit!

  setup %{conn: conn} do
    # Set up authenticated connection with API key
    conn = setup_authenticated_conn(conn, credits: 100)
    {:ok, conn: conn}
  end

  describe "decision_gates field extraction" do
    test "extracts and transforms platform gates correctly", %{conn: conn} do
      mock_result = create_complete_platform_gates_result()

      TestHelpers.with_mocked_analysis mock_result do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{
            "content" => "Test platform gates extraction",
            "platform" => "x"
          })

        assert %{
                 "platform_intelligence" => platform_intel
               } = json_response(conn, 200)

        # Verify decision_gates structure
        assert decision_gates = platform_intel["decision_gates"]

        # Test all platform gate fields are present
        Enum.each(["x", "linkedin", "instagram", "tiktok"], fn platform ->
          gate = decision_gates[platform]
          assert gate["gate_type"]
          assert gate["gate_pass_probability"]
          assert gate["expected_reach_multiplier"]
        end)

        # Verify platform-specific fields
        assert decision_gates["x"]["viral_amplification_likely"] == true
        assert decision_gates["linkedin"]["professional_resonance"] == true
        assert decision_gates["instagram"]["explore_page_potential"] == false
        assert decision_gates["tiktok"]["delayed_viral_potential"] == true
      end
    end

    test "handles partial platform gates data", %{conn: conn} do
      mock_result = %{
        confidence: 0.8,
        platform_gates: %{
          platforms: %{
            # Only X platform data
            x: %{
              gate_type: :retweet_velocity,
              gate_pass_probability: 0.9
            }
            # Missing other platforms
          },
          summary: %{
            best_platform: :x
          }
        }
      }

      TestHelpers.with_mocked_analysis mock_result do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{"content" => "Test partial"})

        assert %{
                 "platform_intelligence" => platform_intel
               } = json_response(conn, 200)

        decision_gates = platform_intel["decision_gates"]
        assert Map.keys(decision_gates) == ["x"]
        assert decision_gates["x"]["gate_pass_probability"] == 0.9
      end
    end
  end

  describe "decision_gates_summary field population" do
    test "includes all summary fields when present", %{conn: conn} do
      mock_result = %{
        confidence: 0.75,
        platform_gates: %{
          platforms: %{},
          summary: %{
            best_platform: :linkedin,
            best_platform_probability: 0.92,
            average_gate_probability: 0.73,
            viral_potential_detected: true,
            recommended_platforms: [:linkedin, :x]
          }
        }
      }

      TestHelpers.with_mocked_analysis mock_result do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{"content" => "Test summary"})

        assert %{
                 "platform_intelligence" => %{
                   "decision_gates_summary" => summary
                 }
               } = json_response(conn, 200)

        assert summary["best_platform"] == "linkedin"
        assert summary["best_platform_probability"] == 0.92
        assert summary["average_gate_probability"] == 0.73
        assert summary["viral_potential_detected"] == true
        assert summary["recommended_platforms"] == ["linkedin", "x"]
        # confidence_explanation is not implemented in the controller
      end
    end

    test "provides default summary for missing data", %{conn: conn} do
      mock_result = %{
        confidence: 0.6,
        # No platform_gates at all
        uncertainty: 0.3
      }

      TestHelpers.with_mocked_analysis mock_result do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{"content" => "No gates"})

        assert %{
                 "platform_intelligence" => %{
                   "decision_gates_summary" => summary
                 }
               } = json_response(conn, 200)

        assert is_nil(summary["best_platform"])
        assert is_nil(summary["best_platform_probability"])
        assert is_nil(summary["average_gate_probability"])
        assert is_nil(summary["viral_potential_detected"])
        assert summary["recommended_platforms"] == []
      end
    end
  end

  describe "platform ID normalization" do
    test "converts all atom platform IDs to strings", %{conn: conn} do
      mock_result = %{
        confidence: 0.8,
        platform_gates: %{
          platforms: %{
            # Using atoms (as PlatformGates.evaluate_gates returns)
            x: %{gate_pass_probability: 0.85},
            linkedin: %{gate_pass_probability: 0.72},
            instagram: %{gate_pass_probability: 0.68},
            tiktok: %{gate_pass_probability: 0.55},
            youtube: %{gate_pass_probability: 0.45}
          },
          summary: %{
            best_platform: :x,
            recommended_platforms: [:x, :linkedin, :instagram]
          }
        }
      }

      TestHelpers.with_mocked_analysis mock_result do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{"content" => "Test atoms"})

        response = json_response(conn, 200)
        decision_gates = response["platform_intelligence"]["decision_gates"]
        summary = response["platform_intelligence"]["decision_gates_summary"]

        # All keys should be strings
        assert Map.keys(decision_gates) |> Enum.all?(&is_binary/1)
        assert "x" in Map.keys(decision_gates)
        assert "linkedin" in Map.keys(decision_gates)

        # Summary should use strings
        assert summary["best_platform"] == "x"
        assert summary["recommended_platforms"] == ["x", "linkedin", "instagram"]

        # Should NOT have any atom keys
        refute Map.has_key?(decision_gates, :x)
        refute Map.has_key?(decision_gates, :linkedin)
      end
    end

    test "handles mixed string/atom platform IDs", %{conn: conn} do
      mock_result = %{
        confidence: 0.7,
        platform_gates: %{
          platforms: %{
            # Mixed atoms and strings (shouldn't happen but be defensive)
            :x => %{gate_pass_probability: 0.8},
            "linkedin" => %{gate_pass_probability: 0.7}
          },
          summary: %{
            # String
            best_platform: "linkedin",
            # Mixed
            recommended_platforms: [:x, "linkedin"]
          }
        }
      }

      TestHelpers.with_mocked_analysis mock_result do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{"content" => "Mixed IDs"})

        response = json_response(conn, 200)
        decision_gates = response["platform_intelligence"]["decision_gates"]
        summary = response["platform_intelligence"]["decision_gates_summary"]

        # All should be normalized to strings
        assert Map.has_key?(decision_gates, "x")
        assert Map.has_key?(decision_gates, "linkedin")
        assert summary["recommended_platforms"] == ["x", "linkedin"]
      end
    end
  end

  describe "error handling and edge cases" do
    test "handles malformed platform_gates structure", %{conn: conn} do
      mock_result = %{
        confidence: 0.6,
        # Invalid type
        platform_gates: "not_a_map"
      }

      TestHelpers.with_mocked_analysis mock_result do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{"content" => "Malformed"})

        assert %{
                 "platform_intelligence" => platform_intel
               } = json_response(conn, 200)

        # Should handle gracefully with empty defaults
        assert platform_intel["decision_gates"] == %{}
        assert platform_intel["decision_gates_summary"]["recommended_platforms"] == []
      end
    end

    test "handles nil values in gate data", %{conn: conn} do
      mock_result = %{
        confidence: 0.7,
        platform_gates: %{
          platforms: %{
            x: %{
              gate_type: nil,
              gate_pass_probability: nil,
              expected_reach_multiplier: nil
            }
          },
          summary: nil
        }
      }

      TestHelpers.with_mocked_analysis mock_result do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{"content" => "Nil values"})

        assert %{
                 "platform_intelligence" => platform_intel
               } = json_response(conn, 200)

        # Should include the gate even with nil values
        assert platform_intel["decision_gates"]["x"]
        assert is_nil(platform_intel["decision_gates"]["x"]["gate_type"])

        # Summary should have defaults
        assert is_nil(platform_intel["decision_gates_summary"]["best_platform"])
      end
    end

    test "preserves backward compatibility with legacy fields", %{conn: conn} do
      mock_result = create_complete_platform_gates_result()

      TestHelpers.with_mocked_analysis mock_result do
        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/sparkline/v1/analyze", %{"content" => "Legacy test"})

        assert %{
                 "platform_intelligence" => platform_intel
               } = json_response(conn, 200)

        # New fields
        assert platform_intel["decision_gates"]
        assert platform_intel["decision_gates_summary"]

        # Legacy fields should still exist
        assert platform_intel["gates_passed"]
        assert platform_intel["platform_scores"]
        assert platform_intel["optimal_platform"]
      end
    end
  end

  # Helper functions

  defp create_complete_platform_gates_result do
    %{
      confidence: 0.85,
      uncertainty: 0.1,
      epistemic_metadata: %{
        total_signals: 8,
        ignored_signals: 0
      },
      platform_gates: %{
        platforms: %{
          x: %{
            gate_type: :retweet_velocity,
            threshold: 0.01,
            measured_value: 0.03,
            gate_pass_probability: 0.88,
            expected_reach_multiplier: 3.5,
            viral_amplification_likely: true,
            confidence_interval: [0.82, 0.94]
          },
          linkedin: %{
            gate_type: :engagement_ratio,
            threshold: 0.02,
            measured_value: 0.025,
            gate_pass_probability: 0.76,
            expected_reach_multiplier: 2.1,
            professional_resonance: true,
            thought_leader_potential: true
          },
          instagram: %{
            gate_type: :early_engagement_window,
            threshold: 0.05,
            measured_value: 0.035,
            gate_pass_probability: 0.62,
            expected_reach_multiplier: 1.8,
            explore_page_potential: false,
            story_worthy: true
          },
          tiktok: %{
            gate_type: :performance_score,
            view_threshold: 1000,
            measured_views: 1200,
            gate_pass_probability: 0.70,
            expected_reach_multiplier: 8.0,
            delayed_viral_potential: true,
            fyp_likelihood: 0.65
          }
        },
        summary: %{
          best_platform: :x,
          best_platform_probability: 0.88,
          average_gate_probability: 0.74,
          viral_potential_detected: true,
          recommended_platforms: [:x, :linkedin, :tiktok]
        },
        metadata: %{
          gate_models_version: "1.2.0",
          processing_time_us: 2345,
          sample_size: 10_000
        }
      },
      processing_time_ms: 75
    }
  end
end
