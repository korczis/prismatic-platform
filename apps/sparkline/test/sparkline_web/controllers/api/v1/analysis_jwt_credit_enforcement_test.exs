defmodule SparklineWeb.Api.V1.AnalysisJwtCreditEnforcementTest do
  use SparklineWeb.ConnCase, async: false

  alias Sparkline.{Auth, Workspace}
  alias Sparkline.Billing.LedgerIntegration

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  setup do
    # Create user and workspace
    user = user_fixture()
    workspace = workspace_fixture(user)

    # Generate JWT token for authentication
    {:ok, token, _claims} = Auth.Guardian.encode_and_sign(user)

    # Create API key for the workspace (needed by JWT endpoint)
    {:ok, api_key, raw_key} =
      Auth.create_api_key(workspace.id, %{
        "name" => "Test Key",
        "permissions" => ["sparkline.analyze"],
        "created_by_id" => user.id
      })

    # Add the raw key to the api_key struct for testing
    api_key_with_key = Map.put(api_key, :key, raw_key)

    {:ok, user: user, workspace: workspace, token: token, api_key: api_key_with_key}
  end

  describe "JWT analyze endpoint credit enforcement" do
    test "returns 402 when user has zero credits", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Ensure workspace has 0 credits (balance is initially 0 for new workspaces)

      # Attempt to analyze with JWT endpoint
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Test content that should be blocked due to no credits"
        })

      # Should get 402 Payment Required
      assert json_response(conn, 402)
      response = json_response(conn, 402)

      assert response["error"]["code"] == "insufficient_credits"
      assert response["error"]["message"] =~ "No credits available"
      assert response["error"]["upgrade_url"] == "/billing"
    end

    test "returns 202 when user has credits available", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Give workspace some credits through a credit transaction
      {:ok, _transaction} =
        Sparkline.Billing.CreditLedger.add_credits(workspace.id, 10, %{
          source: "test_credit",
          description: "Test credits for JWT analysis"
        })

      # Attempt to analyze with JWT endpoint
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt?wait=false", %{
          "content" => "Test content that should succeed with available credits"
        })

      # Should get 202 Accepted (async mode)
      assert response = json_response(conn, 202)
      assert response["id"]
      assert response["status"] == "pending"

      # Verify credit was consumed
      balance_after = LedgerIntegration.get_balance(workspace.id)
      assert balance_after < 10
    end

    test "does not consume credits for invalid content", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Give workspace some credits through a credit transaction
      {:ok, _transaction} =
        Sparkline.Billing.CreditLedger.add_credits(workspace.id, 10, %{
          source: "test_credit",
          description: "Test credits for JWT analysis"
        })

      # Send nonsense content
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt", %{
          "content" => "asdfghjkl qwerty zxcvbnm"
        })

      # Should get 422 for invalid content
      assert json_response(conn, 422)

      # Verify credits were NOT consumed
      assert LedgerIntegration.get_balance(workspace.id) == 10
    end

    test "does not consume credits for content needing clarification", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Give workspace some credits through a credit transaction
      {:ok, _transaction} =
        Sparkline.Billing.CreditLedger.add_credits(workspace.id, 10, %{
          source: "test_credit",
          description: "Test credits for JWT analysis"
        })

      # Send too-short content
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Hi"
        })

      # Should get 200 with needs_clarification status
      assert response = json_response(conn, 200)
      assert response["status"] == "needs_clarification"

      # Verify credits were NOT consumed
      assert LedgerIntegration.get_balance(workspace.id) == 10
    end

    test "synchronous mode (wait=true) also enforces credit checks", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Ensure workspace has 0 credits (balance is initially 0 for new workspaces)

      # Attempt synchronous analyze with JWT endpoint
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt?wait=true&timeout_ms=100", %{
          "content" => "Test content for synchronous mode with no credits"
        })

      # Should still get 402 Payment Required
      assert json_response(conn, 402)
      response = json_response(conn, 402)

      assert response["error"]["code"] == "insufficient_credits"
    end

    test "credit check happens before any processing", %{
      conn: conn,
      workspace: workspace,
      token: token
    } do
      # Ensure workspace has 0 credits (balance is initially 0 for new workspaces)

      # Send valid image analysis request (which would normally be expensive)
      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt", %{
          "image_url" => "https://example.com/test.jpg",
          "caption" => "Test image that should be blocked before processing"
        })

      # Should get 402 immediately without processing the image
      assert json_response(conn, 402)
      response = json_response(conn, 402)

      # Verify the error is about credits, not image processing
      assert response["error"]["code"] == "insufficient_credits"
      # No image download or processing should have occurred
    end
  end

  describe "credit enforcement parity with regular analyze endpoint" do
    test "both endpoints enforce credits consistently", %{
      conn: conn,
      workspace: workspace,
      token: token,
      api_key: api_key
    } do
      # Ensure workspace has 0 credits (balance is initially 0 for new workspaces)

      # Test regular analyze endpoint
      regular_conn =
        conn
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> post("/api/v1/analyze", %{
          "content" => "Test content for regular endpoint"
        })

      assert json_response(regular_conn, 402)

      # Test JWT analyze endpoint
      jwt_conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> put_req_header("x-workspace-id", workspace.id)
        |> post("/api/v1/analyze_jwt", %{
          "content" => "Test content for JWT endpoint"
        })

      assert json_response(jwt_conn, 402)

      # Both should return same error structure
      regular_error = json_response(regular_conn, 402)["error"]
      jwt_error = json_response(jwt_conn, 402)["error"]

      assert regular_error["code"] == jwt_error["code"]
      assert regular_error["code"] == "insufficient_credits"
    end
  end
end
