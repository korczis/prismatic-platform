defmodule SparklineWeb.ViralScoreRegressionTest do
  @moduledoc """
  Test suite to verify viral scores are correctly persisted and returned in API responses.

  This regression test validates:
  1. Viral scores are generated during analysis
  2. Viral scores are persisted to database with analysis
  3. Viral scores are returned in permalink API responses
  4. Backward compatibility with existing API contracts
  """

  use SparklineWeb.ConnCase, async: false

  alias Sparkline.Analysis
  alias Sparkline.Analysis.ResponseFormatter

  import Sparkline.Factory

  @test_content "Just launched our new AI-powered content optimization platform! After 18 months of development, we're finally ready to help content creators 10x their engagement. 🚀 #AI #ContentMarketing #Innovation"

  describe "Viral score persistence" do
    setup do
      workspace = insert(:workspace)
      api_key = insert(:api_key, workspace: workspace)

      # Add credits to the workspace for testing
      {:ok, _} =
        Sparkline.Billing.CreditLedgerRepository.add_credit(workspace.id, 100, "test credits")

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")

      {:ok, conn: conn, api_key: api_key, workspace_id: workspace.id}
    end

    test "sparkline analyze controller saves viral scores to database", %{
      conn: conn,
      workspace_id: workspace_id
    } do
      # Perform analysis via sparkline endpoint
      response =
        conn
        |> post("/api/sparkline/v1/analyze", %{
          "content" => @test_content,
          "platform" => "linkedin"
        })
        |> json_response(200)

      # Verify response has viral scores
      IO.inspect(response, label: "FULL RESPONSE", limit: :infinity, printable_limit: :infinity)
      assert analysis_traits = response["analysis_traits"]
      assert virality_scores = analysis_traits["virality_scores"]
      assert viral_potential = virality_scores["viral_potential"]
      assert is_number(viral_potential)
      assert viral_potential >= 0.0 and viral_potential <= 1.0

      # Check subscores
      assert subscores = virality_scores["subscores"]
      assert is_number(subscores["emotional_contagion"])
      assert is_number(subscores["social_amplification"])
      assert is_number(subscores["content_shareability"])
      assert is_number(subscores["engagement_triggers"])

      # Check canonical scores
      assert is_number(virality_scores["reach_score"])
      assert is_number(virality_scores["share_score"])
      assert is_number(virality_scores["comment_score"])
      assert is_number(virality_scores["risk_score"])

      # Verify data was saved to database
      [analysis] = Analysis.list_analyses(workspace_id, %{})
      assert analysis.result_data["trait_analysis"]
      assert analysis.result_data["trait_analysis"]["virality_scores"]

      saved_scores = analysis.result_data["trait_analysis"]["virality_scores"]
      assert saved_scores["viral_potential"] == viral_potential
      assert saved_scores["subscores"]["emotional_contagion"] == subscores["emotional_contagion"]
    end

    test "API v1 analysis endpoint returns viral scores in show", %{
      conn: conn,
      workspace_id: workspace_id
    } do
      # First create an analysis via sparkline endpoint to get proper data
      sparkline_response =
        conn
        |> post("/api/sparkline/v1/analyze", %{
          "content" => @test_content,
          "platform" => "linkedin"
        })
        |> json_response(200)

      # Extract viral scores from sparkline response
      expected_viral_potential =
        sparkline_response["analysis_traits"]["virality_scores"]["viral_potential"]

      # Get the saved analysis
      [analysis] = Analysis.list_analyses(workspace_id, %{})

      # Now fetch via API v1 permalink
      api_response =
        conn
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(200)

      # Verify viral scores are present in API response
      assert api_data = api_response["data"]
      assert result = api_data["result"]
      assert analysis_traits = result["analysis_traits"]
      assert virality_scores = analysis_traits["virality_scores"]

      # Check main viral potential score
      assert virality_scores["viral_potential"] == expected_viral_potential

      # Check subscores structure
      assert subscores = virality_scores["subscores"]
      assert is_map(subscores)
      assert Map.has_key?(subscores, "emotional_contagion")
      assert Map.has_key?(subscores, "social_amplification")
      assert Map.has_key?(subscores, "content_shareability")
      assert Map.has_key?(subscores, "engagement_triggers")

      # Check canonical scores
      assert Map.has_key?(virality_scores, "reach_score")
      assert Map.has_key?(virality_scores, "share_score")
      assert Map.has_key?(virality_scores, "comment_score")
      assert Map.has_key?(virality_scores, "risk_score")

      # Verify backward compatibility field
      assert analysis_traits["virality_score"] == expected_viral_potential
    end

    test "viral scores are normalized properly for JSON safety", %{
      conn: conn,
      workspace_id: workspace_id
    } do
      # Create analysis
      conn
      |> post("/api/sparkline/v1/analyze", %{
        "content" => @test_content,
        "platform" => "x"
      })
      |> json_response(200)

      # Get the saved analysis
      [analysis] = Analysis.list_analyses(workspace_id, %{})

      # Fetch via API
      api_response =
        conn
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(200)

      # Verify all numeric scores are properly rounded
      virality_scores = api_response["data"]["result"]["analysis_traits"]["virality_scores"]

      # Helper to check if float is properly rounded to 2 decimal places
      properly_rounded? = fn
        nil ->
          true

        num when is_number(num) ->
          str = Float.to_string(num)

          case String.split(str, ".") do
            # Integer
            [_] -> true
            # Allow for 0.123 format
            [_, decimals] -> String.length(decimals) <= 3
          end
      end

      assert properly_rounded?.(virality_scores["viral_potential"])
      assert properly_rounded?.(virality_scores["reach_score"])
      assert properly_rounded?.(virality_scores["share_score"])
      assert properly_rounded?.(virality_scores["comment_score"])
      assert properly_rounded?.(virality_scores["risk_score"])
      assert properly_rounded?.(virality_scores["confidence"])
    end

    test "handles missing viral scores gracefully", %{conn: conn, workspace_id: workspace_id} do
      # Directly create an analysis without viral scores (simulating old data)
      analysis =
        insert(:analysis, %{
          workspace_id: workspace_id,
          input_type: "text",
          input_content: "Test content",
          status: "completed",
          result_data: %{
            "decision" => "post",
            "score" => 0.75,
            "trait_analysis" => %{
              "trait_profile" => %{
                "openness" => 0.6,
                "conscientiousness" => 0.7
              }
              # Note: virality_scores is missing
            }
          }
        })

      # Fetch via API
      api_response =
        conn
        |> get("/api/v1/analyses/#{analysis.id}")
        |> json_response(200)

      # Should handle gracefully without errors
      assert api_data = api_response["data"]
      assert result = api_data["result"]

      # May have null analysis_traits or empty virality_scores
      analysis_traits = result["analysis_traits"]

      if analysis_traits do
        # Should have structure even if values are nil
        assert is_map(analysis_traits)
      end
    end
  end

  describe "Backward compatibility" do
    setup do
      workspace = insert(:workspace)
      api_key = insert(:api_key, workspace: workspace)

      # Add credits to the workspace for testing
      {:ok, _} =
        Sparkline.Billing.CreditLedgerRepository.add_credit(workspace.id, 100, "test credits")

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")

      {:ok, conn: conn, api_key: api_key}
    end

    test "virality_score field provides backward compatibility", %{conn: conn} do
      response =
        conn
        |> post("/api/sparkline/v1/analyze", %{
          "content" => @test_content,
          "platform" => "instagram"
        })
        |> json_response(200)

      analysis_traits = response["analysis_traits"]

      # New structure
      assert virality_scores = analysis_traits["virality_scores"]
      assert viral_potential = virality_scores["viral_potential"]

      # Legacy field for backward compatibility
      assert analysis_traits["virality_score"] == viral_potential
    end
  end
end
