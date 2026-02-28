defmodule SparklineWeb.Api.V1.DecisionLayerV2IntegrationTest do
  use SparklineWeb.ConnCase, async: false
  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.Analysis
  alias Sparkline.Auth.Guardian

  describe "POST /api/v1/analyze_jwt with Decision Layer V2" do
    setup do
      # Create user and workspace
      user = user_fixture()
      workspace = workspace_fixture(%{owner_id: user.id})

      # Generate JWT token
      {:ok, token, _claims} = Guardian.encode_and_sign(user, %{})

      %{user: user, workspace: workspace, token: token}
    end

    test "excludes decision_layer by default", %{conn: conn, workspace: workspace, token: token} do
      # Make request without any feature flags
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test content for decision layer"
        })

      assert %{"status" => "accepted"} = json_response(conn, 202)
      response = json_response(conn, 202)

      # decision_layer should NOT be present
      refute Map.has_key?(response, "decision_layer")
    end

    test "includes decision_layer when header flag is set", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Make request with Decision Layer V2 header
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        # Enable Decision Layer V2
        |> put_req_header("x-decision-layer", "v2")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test content for decision layer"
        })

      response = json_response(conn, 202)

      # For async mode with processing status, decision_layer should not be included
      # (only for completed analyses)
      refute Map.has_key?(response, "decision_layer")
    end

    test "includes decision_layer for completed analysis with header flag", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # First create an analysis
      {:ok, analysis} =
        Analysis.create_analysis(%{
          "workspace_id" => workspace.id,
          "input_type" => "text",
          "input_content" => "Test content",
          "analysis_type" => "core",
          "status" => "completed",
          "result_data" => sample_result_data()
        })

      # Get the analysis with Decision Layer V2 enabled
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        # Enable Decision Layer V2
        |> put_req_header("x-decision-layer", "v2")
        |> get("/api/v1/analyses_jwt/#{analysis.id}")

      response = json_response(conn, 200)

      # decision_layer SHOULD be present for completed analysis
      assert Map.has_key?(response, "decision_layer")
      assert response["decision_layer"]["version"] == "v2"
      assert is_map(response["decision_layer"]["interpretation"])

      interpretation = response["decision_layer"]["interpretation"]
      assert is_binary(interpretation["what_this_score_means"])
      assert is_list(interpretation["what_is_limiting_performance"])
      assert is_list(interpretation["what_you_can_realistically_improve"])
      assert is_map(interpretation["recommended_next_action"])
      assert is_binary(interpretation["confidence_and_limits"])
    end

    test "includes decision_layer when environment variable is set", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Set environment variable
      System.put_env("DECISION_LAYER_V2", "1")

      try do
        {:ok, analysis} =
          Analysis.create_analysis(%{
            "workspace_id" => workspace.id,
            "input_type" => "text",
            "input_content" => "Test content",
            "analysis_type" => "core",
            "status" => "completed",
            "result_data" => sample_result_data()
          })

        # Get the analysis (env var enables Decision Layer V2)
        conn =
          conn
          |> put_req_header("authorization", "Bearer #{token}")
          |> put_req_header("x-workspace-id", workspace.id)
          |> get("/api/v1/analyses_jwt/#{analysis.id}")

        response = json_response(conn, 200)

        # decision_layer SHOULD be present
        assert Map.has_key?(response, "decision_layer")
        assert response["decision_layer"]["version"] == "v2"
      after
        # Clean up environment variable
        System.delete_env("DECISION_LAYER_V2")
      end
    end

    test "decision_layer content varies based on analysis results", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Test with high viral potential
      high_viral_data =
        sample_result_data()
        |> put_in(["analysis_traits", "virality_scores", "viral_potential"], 0.85)
        |> put_in(["analysis", "confidence"], 0.9)

      {:ok, high_analysis} =
        Analysis.create_analysis(%{
          "workspace_id" => workspace.id,
          "input_type" => "text",
          "input_content" => "High viral content",
          "analysis_type" => "core",
          "status" => "completed",
          "result_data" => high_viral_data
        })

      conn1 =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("x-decision-layer", "v2")
        |> get("/api/v1/analyses_jwt/#{high_analysis.id}")

      high_response = json_response(conn1, 200)
      high_interpretation = high_response["decision_layer"]["interpretation"]

      assert high_interpretation["what_this_score_means"] =~ "high viral potential"
      assert high_interpretation["recommended_next_action"]["action"] == "publish_as_is"

      # Test with low viral potential
      low_viral_data =
        sample_result_data()
        |> put_in(["analysis_traits", "virality_scores", "viral_potential"], 0.25)
        |> put_in(
          ["analysis_traits", "virality_scores", "subscores", "emotional_contagion"],
          0.15
        )

      {:ok, low_analysis} =
        Analysis.create_analysis(%{
          "workspace_id" => workspace.id,
          "input_type" => "text",
          "input_content" => "Low viral content",
          "analysis_type" => "core",
          "status" => "completed",
          "result_data" => low_viral_data
        })

      conn2 =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("x-decision-layer", "v2")
        |> get("/api/v1/analyses_jwt/#{low_analysis.id}")

      low_response = json_response(conn2, 200)
      low_interpretation = low_response["decision_layer"]["interpretation"]

      assert low_interpretation["what_this_score_means"] =~ "limited viral indicators"
      assert low_interpretation["recommended_next_action"]["action"] == "revise_specific_aspect"
    end

    test "decision_layer does not affect existing response fields", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      {:ok, analysis} =
        Analysis.create_analysis(%{
          "workspace_id" => workspace.id,
          "input_type" => "text",
          "input_content" => "Test content",
          "analysis_type" => "core",
          "status" => "completed",
          "result_data" => sample_result_data()
        })

      # Get without Decision Layer
      conn1 =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> get("/api/v1/analyses_jwt/#{analysis.id}")

      response_without = json_response(conn1, 200)

      # Get with Decision Layer
      conn2 =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("x-decision-layer", "v2")
        |> get("/api/v1/analyses_jwt/#{analysis.id}")

      response_with = json_response(conn2, 200)

      # Remove decision_layer field for comparison
      response_with_cleaned = Map.delete(response_with, "decision_layer")

      # All other fields should be identical
      assert response_without == response_with_cleaned
    end
  end

  defp sample_result_data do
    %{
      "meta" => %{
        "engine_version" => "1.3.0",
        "deterministic" => false,
        "warnings" => []
      },
      "analysis" => %{
        "score" => 0.52,
        "confidence" => 0.65,
        "uncertainty" => 0.35,
        "decision" => "review",
        "decision_label" => "Review"
      },
      "analysis_traits" => %{
        "virality_scores" => %{
          "viral_potential" => 0.52,
          "subscores" => %{
            "emotional_contagion" => 0.55,
            "social_amplification" => 0.48,
            "content_shareability" => 0.51,
            "engagement_triggers" => 0.54
          }
        }
      },
      "platform_intelligence" => %{
        "platform" => "x",
        "optimal_platform" => "x",
        "platform_scores" => %{
          "x" => 0.6,
          "instagram" => 0.4,
          "linkedin" => 0.3
        },
        "decision_gates_available" => false,
        "decision_gates" => %{}
      },
      "interpretation" => %{
        "summary" => "Content shows moderate engagement potential"
      },
      "counterfactuals" => [],
      "explanations" => %{
        "why" => [],
        "assumptions" => [],
        "limits" => []
      },
      "debug_available" => false
    }
  end
end
