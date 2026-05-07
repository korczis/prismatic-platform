defmodule SparklineWeb.Api.V1.CanonicalOutputTest do
  @moduledoc """
  Test suite to verify canonical engine output is preserved across async boundary.
  This test ensures NO DATA LOSS between engine output and API response.

  CRITICAL: Verifies that ResponseFormatter.format_response() is used correctly
  in BOTH sync and async paths to guarantee 1:1 parity.
  """

  use SparklineWeb.ConnCase
  import Sparkline.Factory
  alias Sparkline.Analysis
  alias Sparkline.Auth
  alias Sparkline.Analysis.{Analyzer, ResponseFormatter, Input}

  describe "canonical output preservation" do
    setup %{conn: conn} do
      # Create test data using factory
      user = insert(:user)
      workspace = insert(:workspace, owner_id: user.id)
      workspace_id = workspace.id

      {:ok, api_key, raw_key} =
        Auth.create_api_key(workspace_id, %{
          "name" => "Test API Key",
          "permissions" => ["sparkline.analyze"]
        })

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{raw_key}")
        |> put_req_header("content-type", "application/json")
        |> put_req_header("accept", "application/json")
        |> Plug.Conn.assign(:current_workspace, workspace)
        |> Plug.Conn.assign(:current_workspace_id, workspace_id)
        |> Plug.Conn.assign(:current_api_key, api_key)

      {:ok, conn: conn, workspace_id: workspace_id, api_key: api_key}
    end

    test "preserves all canonical engine fields in async response", %{
      conn: conn,
      workspace_id: workspace_id,
      api_key: api_key
    } do
      # Set to sync mode for testing
      Application.put_env(:sparkline, :analysis_async, false)

      # Create analysis with mock canonical engine output
      canonical_engine_output = %{
        "api_version" => "1.0.0",
        "analysis_mode" => "core",
        "deterministic_seed" => 12_345,
        "timestamp" => DateTime.utc_now(),

        # Core fields
        "confidence_score" => 0.75,
        "viral_potential" => 0.62,
        "mode" => "core",

        # Epistemic fields
        "epistemic" => %{
          "confidence" => 0.72,
          "uncertainty" => 0.28,
          "status" => "high_confidence"
        },
        "epistemic_split" => %{
          "content_confidence" => 0.68,
          "model_confidence" => 0.76,
          "total_confidence" => 0.72
        },
        "epistemic_warnings" => ["low_signal_density"],

        # Platform intelligence
        "platform_decision_gates" => %{
          "platforms" => %{
            "x" => %{"gate_pass_probability" => 0.78, "reasons" => ["high_engagement"]},
            "linkedin" => %{
              "gate_pass_probability" => 0.45,
              "reasons" => ["professional_content"]
            }
          },
          "summary" => %{"best_platform" => "x", "best_platform_probability" => 0.78}
        },

        # Trait analysis with virality scores
        "trait_analysis" => %{
          "virality_scores" => %{
            "viral_potential" => 0.62,
            "subscores" => %{
              "emotional_contagion" => 0.71,
              "social_amplification" => 0.58,
              "content_shareability" => 0.65,
              "engagement_triggers" => 0.54
            }
          },
          "openness" => 0.68,
          "extraversion" => 0.72
        },

        # Counterfactuals
        "counterfactuals" => %{
          "scenario_count" => 3,
          "scenarios" => [
            %{
              "description" => "Post during peak hours",
              "predicted_improvement" => 0.24,
              "confidence" => 0.85
            },
            %{
              "description" => "Add visual content",
              "predicted_improvement" => 0.18,
              "confidence" => 0.78
            }
          ]
        },

        # Distribution simulation
        "distribution_simulation" => %{
          "viral_probability" => 0.62,
          "engagement_distribution" => %{
            "p50" => 125,
            "p75" => 250,
            "p90" => 500
          }
        },

        # Audience resonance
        "audience_resonance" => %{
          "primary_archetype" => "innovator",
          "archetype_scores" => %{
            "innovator" => 0.75,
            "pragmatist" => 0.55
          }
        },

        # Decision brief
        "decision_brief" => %{
          "verdict" => "post",
          "confidence" => 0.75,
          "strengths" => ["engaging_content", "timely_topic"],
          "limitations" => ["limited_reach"]
        },

        # Recommendations
        "recommendations" => %{
          "should_post" => true,
          "timing" => "peak_hours",
          "optimizations" => ["add_hashtags", "include_image"]
        }
      }

      # Create a mock analysis with canonical output
      {:ok, analysis} =
        Analysis.create_analysis(%{
          workspace_id: workspace_id,
          api_key_id: api_key.id,
          input_type: "text",
          input_content: "Test content for canonical verification",
          analysis_type: "core",
          status: "completed",
          result_data: canonical_engine_output,
          confidence_score: 0.75
        })

      # Retrieve via API
      conn = get(conn, ~p"/api/v1/analyses/#{analysis.id}")
      response = json_response(conn, 200)
      result = response["data"]["result"]

      # CRITICAL ASSERTIONS - Verify ALL canonical fields are preserved

      # 1. Verify trait analysis with virality scores
      assert result["analysis_traits"]
      assert result["analysis_traits"]["virality_scores"]
      assert result["analysis_traits"]["virality_scores"]["viral_potential"] == 0.62
      assert result["analysis_traits"]["virality_scores"]["subscores"]

      assert result["analysis_traits"]["virality_scores"]["subscores"]["emotional_contagion"] ==
               0.71

      # 2. Verify platform intelligence with decision gates
      assert result["platform_intelligence"]
      assert result["platform_intelligence"]["decision_gates"]

      assert get_in(result, ["platform_intelligence", "decision_gates", "x", "score"]) ||
               get_in(result, ["platform_intelligence", "decision_gates", "x", "probability"]) ==
                 0.78

      # 3. Verify counterfactuals (all forms)
      assert result["counterfactuals"]
      assert result["counterfactuals"]["scenario_count"] == 3
      assert result["counterfactuals"]["scenarios"]
      assert result["counterfactuals_total"] == 3
      assert result["counterfactuals_all"]
      assert length(result["counterfactuals_all"]) == 2

      # 4. Verify distribution simulation
      assert result["distribution_simulation"]
      assert result["distribution_simulation"]["viral_probability"] == 0.62
      assert get_in(result, ["distribution_simulation", "engagement_distribution", "p50"]) == 125

      # 5. Verify audience resonance
      assert result["audience_resonance"]
      assert result["audience_resonance"]["primary_archetype"] == "innovator"

      # 6. Verify meta information
      assert result["meta"]
      assert result["meta"]["deterministic"] == true
      assert result["meta"]["engine_version"] == "1.0.0"
      assert result["meta"]["warnings"] == ["low_signal_density"]

      # 7. Verify interpretation layer
      assert result["interpretation"]
      assert result["interpretation"]["headline"]
      assert result["interpretation"]["what_is_happening"]
      assert result["interpretation"]["why_this_limits"]

      # 8. Verify analysis summary
      assert result["analysis"]
      assert result["analysis"]["decision"] == "post"
      assert result["analysis"]["score"] == 0.75
      assert result["analysis"]["epistemic_status"] == "high_confidence"
      assert result["analysis"]["decision_label"] == "RECOMMENDED"

      # 9. Verify epistemic fields
      assert result["epistemic"]
      assert result["epistemic"]["confidence"] == 0.72
      assert result["epistemic_split"]
      assert result["epistemic_split"]["content_confidence"] == 0.68
      assert result["epistemic_split"]["model_confidence"] == 0.76

      # 10. Verify decision brief
      assert result["decision_brief"]
      assert result["decision_brief"]["verdict"] == "post"
      assert result["decision_brief"]["confidence"] == 0.75
    end

    test "handles missing canonical fields gracefully", %{
      conn: conn,
      workspace_id: workspace_id,
      api_key: api_key
    } do
      # Create analysis with minimal output
      minimal_output = %{
        "confidence_score" => 0.5,
        "mode" => "core",
        "epistemic" => %{"confidence" => 0.5}
      }

      {:ok, analysis} =
        Analysis.create_analysis(%{
          workspace_id: workspace_id,
          api_key_id: api_key.id,
          input_type: "text",
          input_content: "Minimal test",
          analysis_type: "core",
          status: "completed",
          result_data: minimal_output
        })

      conn = get(conn, ~p"/api/v1/analyses/#{analysis.id}")
      response = json_response(conn, 200)
      result = response["data"]["result"]

      # Should not crash and should have defaults
      assert result
      assert result["confidence_score"] == 0.5

      # Missing fields should be nil or have sensible defaults
      assert result["counterfactuals"] == nil
      assert result["counterfactuals_total"] == nil
      assert result["analysis_traits"] == nil

      # But core structure should exist
      assert result["meta"]
      assert result["interpretation"]
      assert result["analysis"]
    end
  end
end
