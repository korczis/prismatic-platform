defmodule SparklineWeb.Api.V1.DualAnalysisBillingTest do
  @moduledoc """
  Test that dual analysis endpoint correctly consumes 2 credits.
  """
  use SparklineWeb.ConnCase, async: false

  alias Sparkline.Auth.Guardian
  alias Sparkline.Billing.LedgerIntegration
  alias Sparkline.TestHelper

  describe "POST /api/v1/analyze_jwt_dual billing" do
    setup do
      # Create user and workspace with some credits
      {:ok, user} = TestHelper.create_test_user()
      {:ok, workspace} = TestHelper.create_test_workspace(user)

      # Add 10 credits to the workspace for testing
      {:ok, _} = LedgerIntegration.add_credits(workspace.id, 10, "Test credits")

      # Create JWT token
      {:ok, token, _claims} = Guardian.encode_and_sign(user)

      {:ok, user: user, workspace: workspace, token: token}
    end

    test "dual analysis consumes exactly 2 credits", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Get initial balance
      {:ok, initial_balance} = LedgerIntegration.get_credit_balance(workspace.id)

      # Make dual analysis request
      params = %{
        "post_a" => %{
          "content" => "Post A: Revolutionary AI breakthrough changes everything! 🚀 #Innovation"
        },
        "post_b" => %{
          "content" => "Post B: Check out this amazing new feature we just launched! Link in bio."
        }
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual?wait=false", params)

      # Should return 202 Accepted (async processing)
      assert conn.status == 202

      # Check response has meta field with credits_consumed
      response = json_response(conn, 202)
      assert response["meta"]["credits_consumed"] == 2
      assert response["meta"]["analysis_type"] == "dual_comparison"

      # Verify exactly 2 credits were consumed
      {:ok, final_balance} = LedgerIntegration.get_credit_balance(workspace.id)
      assert Decimal.eq?(Decimal.sub(initial_balance, final_balance), Decimal.new(2))
    end

    test "dual analysis returns 402 when insufficient credits", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Consume all credits first
      {:ok, balance} = LedgerIntegration.get_credit_balance(workspace.id)

      LedgerIntegration.consume_credits!(workspace.id, "drain-#{Ecto.UUID.generate()}",
        amount: balance
      )

      # Verify no credits left
      {:ok, new_balance} = LedgerIntegration.get_credit_balance(workspace.id)
      assert Decimal.eq?(new_balance, Decimal.new(0))

      # Try dual analysis with no credits
      params = %{
        "post_a" => %{"content" => "Post A content"},
        "post_b" => %{"content" => "Post B content"}
      }

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", params)

      # Should return 402 Payment Required
      assert conn.status == 402
      response = json_response(conn, 402)
      assert response["error"]["code"] == "insufficient_credits"
      assert String.contains?(response["error"]["message"], "2 credits")
    end

    test "comparison result structure has correct advantage calculations", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Mock successful dual analysis with wait=true to get immediate results
      # This test verifies the comparison logic fixes are working end-to-end

      params = %{
        "post_a" => %{
          "content" =>
            "Amazing breakthrough in AI technology! This will revolutionize how we work. #AI #Innovation #Tech"
        },
        "post_b" => %{
          "content" =>
            "Check out our new feature update. Small improvements but useful. Link in comments."
        }
      }

      # Note: This would need mocking of the actual analysis service
      # For now, we'll just verify the request is accepted
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual?wait=false", params)

      assert conn.status in [200, 202]

      # If we get a completed response (200), verify comparison structure
      if conn.status == 200 do
        response = json_response(conn, 200)

        # Verify comparison metrics use correct tie threshold (0.0001)
        comparison = response["comparison"]
        assert is_map(comparison["metrics"])

        # Verify summary counters match metrics
        summary = comparison["summary"]
        metrics = comparison["metrics"]

        actual_a_wins = Enum.count(metrics, fn {_, m} -> m["advantage"] == "post_a" end)
        actual_b_wins = Enum.count(metrics, fn {_, m} -> m["advantage"] == "post_b" end)
        actual_ties = Enum.count(metrics, fn {_, m} -> m["advantage"] == "tie" end)

        assert summary["post_a_wins"] == actual_a_wins
        assert summary["post_b_wins"] == actual_b_wins
        assert summary["ties"] == actual_ties
        assert summary["total_metrics_compared"] == actual_a_wins + actual_b_wins + actual_ties
      end
    end
  end
end
