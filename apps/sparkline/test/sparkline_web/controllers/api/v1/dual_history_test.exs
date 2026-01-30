defmodule SparklineWeb.Api.V1.DualHistoryTest do
  @moduledoc """
  Tests for the dual comparison history endpoint.
  """
  use SparklineWeb.ConnCase
  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  alias Sparkline.Analysis

  setup %{conn: conn} do
    # Create test user and workspace
    user = user_fixture()
    workspace = workspace_fixture(user)

    # Create JWT token
    {:ok, token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

    conn =
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> put_req_header("x-workspace-id", workspace.id)
      |> put_req_header("content-type", "application/json")

    {:ok, conn: conn, user: user, workspace: workspace}
  end

  describe "GET /api/v1/analyze_jwt_dual/history" do
    test "returns empty list when no comparisons exist", %{conn: conn} do
      conn = get(conn, "/api/v1/analyze_jwt_dual/history")

      assert %{
               "data" => [],
               "meta" => %{
                 "count" => 0,
                 "workspace_id" => _,
                 "timestamp" => _
               }
             } = json_response(conn, 200)
    end

    test "returns dual comparison history", %{conn: conn, workspace: workspace} do
      # Create some test dual comparisons
      comparison_result = %{
        "winner" => "post_a",
        "confidence" => 0.85,
        "confidence_level" => "high",
        "primary_driver_metric" => "viral_score",
        "reason_short" => "Post A outperforms primarily due to superior viral_score.",
        "metrics" => %{
          "viral_score_diff" => 15.0,
          "engagement_rate_diff" => 5.0
        },
        "strengths" => %{
          "post_a" => ["Higher viral potential", "Better engagement rate"],
          "post_b" => ["Clearer messaging"]
        },
        "tradeoffs" => %{
          "post_a" => ["Lower emotional impact"],
          "post_b" => ["Reduced shareability"]
        },
        "recommendation" => "Deploy Post A for better viral_score.",
        "summary" =>
          "Post A demonstrates superior performance (85% confidence), primarily driven by viral_score."
      }

      # Create test analysis records
      {:ok, analysis_a} =
        Analysis.create_analysis(%{
          "workspace_id" => workspace.id,
          "input_type" => "text",
          "input_content" => "Test post A",
          "status" => "completed"
        })

      {:ok, analysis_b} =
        Analysis.create_analysis(%{
          "workspace_id" => workspace.id,
          "input_type" => "text",
          "input_content" => "Test post B",
          "status" => "completed"
        })

      # Create dual comparison using the actual function
      dual_result = %{
        post_a: analysis_a,
        post_b: analysis_b,
        comparison: comparison_result,
        meta: %{
          credits_consumed: 2,
          analysis_type: "dual_comparison",
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
        }
      }

      {:ok, _comparison} =
        Analysis.create_dual_comparison(
          dual_result,
          workspace.id,
          analysis_a,
          analysis_b,
          Ecto.UUID.generate()
        )

      # Fetch history
      conn = get(conn, "/api/v1/analyze_jwt_dual/history")
      response = json_response(conn, 200)

      assert %{
               "data" => [comparison | _],
               "meta" => %{
                 "count" => 1,
                 "workspace_id" => _,
                 "timestamp" => _
               }
             } = response

      # Verify comparison structure
      assert Map.has_key?(comparison, "comparison_id")
      assert Map.has_key?(comparison, "post_a_id")
      assert Map.has_key?(comparison, "post_b_id")
      assert comparison["winner"] == "post_a"
      assert comparison["confidence"] == 0.85
      assert comparison["confidence_level"] == "high"
      assert comparison["primary_driver_metric"] == "viral_score"
      assert Map.has_key?(comparison, "created_at")
      assert Map.has_key?(comparison, "comparison_result")
    end

    test "respects limit parameter", %{conn: conn, workspace: workspace} do
      # Create 5 test comparisons
      for i <- 1..5 do
        {:ok, analysis_a} =
          Analysis.create_analysis(%{
            "workspace_id" => workspace.id,
            "input_type" => "text",
            "input_content" => "Test post A #{i}",
            "status" => "completed"
          })

        {:ok, analysis_b} =
          Analysis.create_analysis(%{
            "workspace_id" => workspace.id,
            "input_type" => "text",
            "input_content" => "Test post B #{i}",
            "status" => "completed"
          })

        dual_result = %{
          post_a: analysis_a,
          post_b: analysis_b,
          comparison: %{
            "winner" => "post_a",
            "confidence" => 0.7 + i * 0.05,
            "confidence_level" => "high",
            "primary_driver_metric" => "viral_score",
            "reason_short" => "Test comparison #{i}"
          },
          meta: %{}
        }

        {:ok, _} =
          Analysis.create_dual_comparison(
            dual_result,
            workspace.id,
            analysis_a,
            analysis_b,
            Ecto.UUID.generate()
          )
      end

      # Request with limit=3
      conn = get(conn, "/api/v1/analyze_jwt_dual/history?limit=3")
      response = json_response(conn, 200)

      assert length(response["data"]) == 3
      assert response["meta"]["count"] == 3
    end

    test "requires authentication", %{conn: conn} do
      conn = conn |> delete_req_header("authorization")
      conn = get(conn, "/api/v1/analyze_jwt_dual/history")

      assert %{
               "error" => %{
                 "code" => "unauthorized",
                 "message" => "Authentication required"
               }
             } = json_response(conn, 401)
    end

    test "enforces workspace access", %{conn: conn} do
      # Create another workspace the user doesn't have access to
      other_user = user_fixture()
      other_workspace = workspace_fixture(other_user)

      conn =
        conn
        |> put_req_header("x-workspace-id", other_workspace.id)

      conn = get(conn, "/api/v1/analyze_jwt_dual/history")

      assert %{
               "error" => %{
                 "code" => "forbidden",
                 "message" => "User is not a member of this workspace"
               }
             } = json_response(conn, 403)
    end

    test "returns comparisons in reverse chronological order", %{conn: conn, workspace: workspace} do
      # Create comparisons with slight time delays
      comparison_ids =
        for i <- 1..3 do
          {:ok, analysis_a} =
            Analysis.create_analysis(%{
              "workspace_id" => workspace.id,
              "input_type" => "text",
              "input_content" => "Post A #{i}",
              "status" => "completed"
            })

          {:ok, analysis_b} =
            Analysis.create_analysis(%{
              "workspace_id" => workspace.id,
              "input_type" => "text",
              "input_content" => "Post B #{i}",
              "status" => "completed"
            })

          dual_result = %{
            post_a: analysis_a,
            post_b: analysis_b,
            comparison: %{
              "winner" => "post_#{if rem(i, 2) == 0, do: "a", else: "b"}",
              "confidence" => 0.7 + i * 0.05,
              "confidence_level" => "high",
              "primary_driver_metric" => "viral_score",
              "reason_short" => "Comparison #{i}"
            },
            meta: %{}
          }

          {:ok, comparison} =
            Analysis.create_dual_comparison(
              dual_result,
              workspace.id,
              analysis_a,
              analysis_b,
              Ecto.UUID.generate()
            )

          # Small delay to ensure different timestamps
          Process.sleep(10)

          comparison.id
        end

      conn = get(conn, "/api/v1/analyze_jwt_dual/history")
      response = json_response(conn, 200)

      returned_ids = Enum.map(response["data"], & &1["comparison_id"])

      # Should be in reverse order (most recent first)
      assert returned_ids == Enum.reverse(comparison_ids)
    end
  end
end
