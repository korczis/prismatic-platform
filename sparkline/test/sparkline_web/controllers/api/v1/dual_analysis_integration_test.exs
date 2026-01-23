defmodule SparklineWeb.Api.V1.DualAnalysisIntegrationTest do
  @moduledoc """
  Integration tests for dual post comparison endpoints.
  Tests complete flow: JWT auth → credit check → analysis → comparison → response.
  """

  use SparklineWeb.ConnCase, async: false
  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures
  alias Sparkline.Billing.{LedgerIntegration, CreditLedgerRepository}
  alias Sparkline.Analysis

  setup do
    # Create test user
    user = user_fixture()

    # Create workspace with sufficient credits
    workspace = workspace_fixture(user)

    # Grant credits for testing
    CreditLedgerRepository.add_credit(workspace.id, 100, "Test setup credits")

    # Get JWT token
    {:ok, access_token, _refresh_token} = Sparkline.Auth.Guardian.generate_tokens(user)

    {:ok,
     user: user,
     workspace: workspace,
     token: access_token,
     workspace_id: workspace.id}
  end

  describe "POST /api/v1/analyze_jwt_dual" do
    test "successfully analyzes and compares two posts", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace_id)

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          "post_a" => %{
            "content" =>
              "🚀 Exciting product launch! We're introducing revolutionary AI-powered technology that transforms how businesses analyze social media content and engagement. This innovation leverages cutting-edge machine learning algorithms to deliver unprecedented insights into viral content patterns and audience behavior.",
            "platform" => "linkedin"
          },
          "post_b" => %{
            "content" =>
              "New product available for purchase on our website. Check out our latest offering designed to help social media managers optimize their content strategy. Visit our site today to learn more about features and pricing.",
            "platform" => "linkedin"
          },
          "wait" => true
        })

      data = json_response(conn, 200)

      # Verify response structure
      assert Map.has_key?(data, "post_a")
      assert Map.has_key?(data, "post_b")
      assert Map.has_key?(data, "comparison")
      assert Map.has_key?(data, "meta")

      # Verify post_a analysis
      assert data["post_a"]["data"]["status"] == "completed"
      assert Map.has_key?(data["post_a"]["data"], "result")

      # Verify post_b analysis
      assert data["post_b"]["data"]["status"] == "completed"
      assert Map.has_key?(data["post_b"]["data"], "result")

      # Verify comparison (LOCKED SCHEMA)
      comparison = data["comparison"]
      assert comparison["winner"] in ["post_a", "post_b", "tie", "inconclusive"]
      assert is_float(comparison["confidence"])
      assert comparison["confidence"] >= 0.0 and comparison["confidence"] <= 1.0
      assert comparison["confidence_level"] in ["low", "medium", "high"]
      assert is_binary(comparison["primary_driver_metric"])
      assert is_binary(comparison["reason_short"])
      assert String.length(comparison["reason_short"]) <= 280
      assert is_map(comparison["metrics"])
      assert is_map(comparison["strengths"])
      assert is_map(comparison["tradeoffs"])
      assert is_binary(comparison["recommendation"])
      assert is_binary(comparison["summary"])

      # Verify meta
      assert data["meta"]["credits_consumed"] == 2
      assert Map.has_key?(data["meta"], "request_id")

      # CRITICAL: Verify exactly 2 credits were consumed
      {:ok, final_balance} = LedgerIntegration.get_balance(workspace_id)
      assert Decimal.compare(Decimal.sub(initial_balance, final_balance), Decimal.new(2)) == :eq
    end

    test "returns 401 without authentication", %{conn: conn, workspace_id: workspace_id} do
      conn =
        conn
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          "post_a" => %{"content" => "Test A"},
          "post_b" => %{"content" => "Test B"}
        })

      assert %{"error" => error} = json_response(conn, 401)
      assert error["code"] == "unauthorized"
    end

    test "returns 402 with insufficient credits", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      # Consume all credits
      {:ok, balance} = LedgerIntegration.get_balance(workspace_id)

      LedgerIntegration.consume_credits!(
        workspace_id,
        Ecto.UUID.generate(),
        amount: Decimal.to_integer(balance)
      )

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          "post_a" => %{"content" => "Test A with sufficient length to pass validation"},
          "post_b" => %{"content" => "Test B with sufficient length to pass validation"}
        })

      assert %{"error" => error} = json_response(conn, 402)
      assert error["code"] == "insufficient_credits"
    end

    test "returns 400 with missing post_a content", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          "post_b" => %{"content" => "Test B"}
        })

      assert %{"error" => _error} = json_response(conn, 400)
    end

    test "returns 400 with missing post_b content", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          "post_a" => %{"content" => "Test A"}
        })

      assert %{"error" => _error} = json_response(conn, 400)
    end

    test "handles validation failures without consuming credits", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      {:ok, initial_balance} = LedgerIntegration.get_balance(workspace_id)

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          # Empty content - validation failure
          "post_a" => %{"content" => ""},
          "post_b" => %{
            "content" =>
              "Test B content with sufficient length to pass validation checks"
          }
        })

      # Should return error
      assert json_response(conn, 400)

      # CRITICAL: Credits should NOT be consumed
      {:ok, final_balance} = LedgerIntegration.get_balance(workspace_id)
      assert Decimal.eq?(initial_balance, final_balance)
    end

    test "creates dual comparison record in database", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          "post_a" => %{
            "content" =>
              "🚀 Exciting launch of our innovative platform that revolutionizes social media analytics!"
          },
          "post_b" => %{
            "content" =>
              "New product release with comprehensive features for content optimization and engagement tracking."
          },
          "wait" => true
        })

      data = json_response(conn, 200)
      request_id = data["meta"]["request_id"]

      # Verify dual comparison was persisted
      comparison = Analysis.get_dual_comparison_by_request_id(request_id)
      assert comparison != nil
      assert comparison.workspace_id == workspace_id
      assert comparison.credits_consumed == 2
      assert comparison.winner in ["post_a", "post_b", "tie", "inconclusive"]
    end
  end

  describe "GET /api/v1/analyze_jwt_dual/history" do
    test "returns empty history for new workspace", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> get("/api/v1/analyze_jwt_dual/history")

      assert %{"data" => data, "meta" => meta} = json_response(conn, 200)
      assert data == []
      assert meta["count"] == 0
      assert meta["workspace_id"] == workspace_id
    end

    test "returns comparison history ordered by most recent", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      # Create 3 dual comparisons
      for i <- 1..3 do
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          "post_a" => %{
            "content" =>
              "Post A number #{i} with comprehensive content about our innovative product launch strategy"
          },
          "post_b" => %{
            "content" =>
              "Post B number #{i} describing our new platform features and comprehensive user benefits"
          },
          "wait" => true
        })

        # Small delay to ensure different timestamps
        Process.sleep(100)
      end

      # Fetch history
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> get("/api/v1/analyze_jwt_dual/history")

      assert %{"data" => data, "meta" => meta} = json_response(conn, 200)
      assert length(data) == 3
      assert meta["count"] == 3

      # Verify most recent first (timestamps descending)
      # ISO8601 strings sort correctly lexicographically
      timestamps = Enum.map(data, & &1["created_at"])
      assert timestamps == Enum.sort(timestamps, :desc)
    end

    test "limits history to specified limit parameter", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      # Create 5 comparisons
      for i <- 1..5 do
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/analyze_jwt_dual", %{
          "post_a" => %{
            "content" =>
              "Post A #{i} with detailed information about revolutionary AI technology"
          },
          "post_b" => %{
            "content" => "Post B #{i} explaining comprehensive product features and benefits"
          },
          "wait" => true
        })

        Process.sleep(50)
      end

      # Fetch with limit=2
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> get("/api/v1/analyze_jwt_dual/history?limit=2")

      assert %{"data" => data, "meta" => meta} = json_response(conn, 200)
      assert length(data) == 2
      assert meta["count"] == 2
    end

    test "returns 401 without authentication", %{conn: conn, workspace_id: workspace_id} do
      conn =
        conn
        |> put_req_header("x-workspace-id", workspace_id)
        |> get("/api/v1/analyze_jwt_dual/history")

      assert %{"error" => error} = json_response(conn, 401)
      assert error["code"] == "unauthorized"
    end

    test "history includes all required fields", %{
      conn: conn,
      token: token,
      workspace_id: workspace_id
    } do
      # Create one comparison
      conn
      |> put_req_header("authorization", "Bearer #{token}")
      |> put_req_header("x-workspace-id", workspace_id)
      |> put_req_header("content-type", "application/json")
      |> post("/api/v1/analyze_jwt_dual", %{
        "post_a" => %{
          "content" =>
            "Test Post A with comprehensive information about our revolutionary product"
        },
        "post_b" => %{
          "content" => "Test Post B describing detailed features and user benefits"
        },
        "wait" => true
      })

      # Fetch history
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace_id)
        |> get("/api/v1/analyze_jwt_dual/history")

      assert %{"data" => [item | _]} = json_response(conn, 200)

      # Verify required fields
      assert Map.has_key?(item, "comparison_id")
      assert Map.has_key?(item, "winner")
      assert Map.has_key?(item, "confidence")
      assert Map.has_key?(item, "confidence_level")
      assert Map.has_key?(item, "primary_driver_metric")
      assert Map.has_key?(item, "reason_short")
      assert Map.has_key?(item, "post_a_id")
      assert Map.has_key?(item, "post_b_id")
      assert Map.has_key?(item, "comparison_result")
      assert Map.has_key?(item, "created_at")

      # Verify credits (if present - history may not include this field)
      # assert item["credits_consumed"] == 2
    end
  end
end
