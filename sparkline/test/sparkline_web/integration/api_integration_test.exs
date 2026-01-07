defmodule SparklineWeb.Integration.ApiIntegrationTest do
  @moduledoc """
  Comprehensive integration tests for the Sparkline API.
  Tests end-to-end flows with real database interactions.
  """

  use SparklineWeb.ConnCase, async: false
  import Sparkline.Factory

  alias Sparkline.{Repo, Auth, Analysis, Billing}

  setup do
    # Clean database state
    # Note: Analysis.Result and Analysis.Document don't exist, use Analysis.Analysis instead
    Repo.delete_all(Analysis.Analysis)
    # Only clean Billing.UsageEvent if it exists
    if Code.ensure_loaded?(Billing.UsageEvent) do
      Repo.delete_all(Billing.UsageEvent)
    end

    :ok
  end

  describe "complete user journey" do
    @tag :integration
    test "user registration → login → analysis → billing", %{conn: conn} do
      # Step 1: Register user
      registration_params = %{
        "email" => "integration@test.com",
        "password" => "TestPassword123!",
        "name" => "Integration Test User"
      }

      conn = post(conn, ~p"/api/v1/auth/register", registration_params)
      assert %{"user" => user_data, "token" => token} = json_response(conn, 201)
      assert user_data["email"] == "integration@test.com"

      # Step 2: Create workspace
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> post(~p"/api/v1/workspaces", %{
          "name" => "Test Workspace",
          "slug" => "test-workspace"
        })

      assert %{"workspace" => workspace} = json_response(conn, 201)
      workspace_id = workspace["id"]

      # Step 3: Create API key
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> post(~p"/api/v1/workspaces/#{workspace_id}/api_keys", %{
          "name" => "Test API Key",
          "permissions" => ["read", "write"]
        })

      assert %{"api_key" => api_key_data} = json_response(conn, 201)
      api_key = api_key_data["key"]

      # Step 4: Perform analysis using API key
      analysis_params = %{
        "text" => "This is an amazing product! Buy now for 50% off!",
        "mode" => "lite"
      }

      conn =
        build_conn()
        |> put_req_header("x-api-key", api_key)
        |> post(~p"/api/v1/analyze", analysis_params)

      assert %{"analysis" => analysis} = json_response(conn, 200)
      assert analysis["mode"] == "lite"
      assert analysis["confidence_score"]
      assert is_list(analysis["reasons"])

      # Step 5: Check usage event was created
      usage_events = Billing.list_workspace_usage(workspace_id)
      assert length(usage_events) == 1
      assert hd(usage_events).event_type == "analysis"

      # Step 6: Get workspace stats
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{token}")
        |> get(~p"/api/v1/workspaces/#{workspace_id}/stats")

      assert %{"stats" => stats} = json_response(conn, 200)
      assert stats["total_analyses"] == 1
      assert stats["usage_count"] == 1
    end
  end

  describe "authentication flow" do
    @tag :integration
    test "complete authentication lifecycle", %{conn: conn} do
      # Register
      user = insert(:user, confirmed_at: nil)

      # Login attempt before confirmation should fail
      conn =
        post(conn, ~p"/api/v1/auth/login", %{
          "email" => user.email,
          "password" => "password123"
        })

      assert json_response(conn, 401)["error"] == "Email not confirmed"

      # Confirm email
      {:ok, confirmed_user} = Auth.confirm_user(user)
      assert confirmed_user.confirmed_at

      # Login should now succeed
      conn =
        build_conn()
        |> post(~p"/api/v1/auth/login", %{
          "email" => user.email,
          "password" => "password123"
        })

      assert %{"token" => access_token, "refresh_token" => refresh_token} =
               json_response(conn, 200)

      # Use access token to get profile
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{access_token}")
        |> get(~p"/api/v1/users/me")

      assert %{"user" => profile} = json_response(conn, 200)
      assert profile["email"] == user.email

      # Refresh token
      conn =
        build_conn()
        |> post(~p"/api/v1/auth/refresh", %{"refresh_token" => refresh_token})

      assert %{"token" => new_token} = json_response(conn, 200)
      assert new_token != access_token

      # Logout
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{new_token}")
        |> post(~p"/api/v1/auth/logout", %{})

      assert response(conn, 204)

      # Old token should no longer work
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer #{new_token}")
        |> get(~p"/api/v1/users/me")

      assert json_response(conn, 401)
    end
  end

  describe "rate limiting" do
    @tag :integration
    test "enforces rate limits per API key", %{conn: conn} do
      api_key = insert(:api_key, rate_limit: 5)

      # Make requests up to the limit
      for _ <- 1..5 do
        conn =
          build_conn()
          |> put_req_header("x-api-key", api_key.key)
          |> post(~p"/api/v1/analyze", %{"text" => "test", "mode" => "lite"})

        assert json_response(conn, 200)
      end

      # Next request should be rate limited
      conn =
        build_conn()
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/v1/analyze", %{"text" => "test", "mode" => "lite"})

      assert json_response(conn, 429)["error"] =~ "Rate limit exceeded"
    end
  end

  describe "quota enforcement" do
    @tag :integration
    test "blocks requests when monthly quota exceeded", %{conn: conn} do
      workspace = insert(:workspace, monthly_quota: 2, usage_count: 2)
      api_key = insert(:api_key, workspace: workspace)

      conn =
        build_conn()
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/v1/analyze", %{"text" => "test", "mode" => "lite"})

      assert json_response(conn, 402)["error"] =~ "Monthly quota exceeded"
    end

    @tag :integration
    test "allows requests within quota", %{conn: conn} do
      workspace = insert(:pro_workspace, monthly_quota: 1000, usage_count: 10)
      api_key = insert(:api_key, workspace: workspace)

      conn =
        build_conn()
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/v1/analyze", %{"text" => "test", "mode" => "pro"})

      assert %{"analysis" => _} = json_response(conn, 200)
    end
  end

  describe "billing webhooks" do
    @tag :integration
    test "handles Dodo webhook events", %{conn: conn} do
      workspace = insert(:workspace)
      subscription = insert(:subscription, workspace: workspace)

      webhook_payload = %{
        "type" => "checkout.session.completed",
        "data" => %{
          "object" => %{
            "id" => "cs_test_123",
            "customer" => subscription.stripe_customer_id,
            "subscription" => "sub_new_123",
            "metadata" => %{
              "workspace_id" => workspace.id
            }
          }
        }
      }

      signature = generate_webhook_signature(webhook_payload)

      conn =
        build_conn()
        |> put_req_header("stripe-signature", signature)
        |> post(~p"/api/webhooks/dodo", webhook_payload)

      assert response(conn, 200)

      # Verify subscription was updated
      updated_sub = Billing.get_subscription(workspace.id)
      assert updated_sub.stripe_subscription_id == "sub_new_123"
    end

    @tag :integration
    test "rejects invalid webhook signatures", %{conn: conn} do
      conn =
        build_conn()
        |> put_req_header("stripe-signature", "invalid")
        |> post(~p"/api/webhooks/dodo", %{})

      assert response(conn, 401)
    end
  end

  describe "error handling" do
    @tag :integration
    test "handles database errors gracefully", %{conn: conn} do
      # Simulate database error by using invalid workspace ID
      api_key = insert(:api_key)

      # Delete the workspace to cause a foreign key violation
      Repo.delete!(api_key.workspace)

      conn =
        build_conn()
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/v1/analyze", %{"text" => "test", "mode" => "lite"})

      assert json_response(conn, 500)["error"] =~ "Internal server error"
    end

    @tag :integration
    test "handles invalid JSON gracefully", %{conn: conn} do
      api_key = insert(:api_key)

      conn =
        build_conn()
        |> put_req_header("x-api-key", api_key.key)
        |> put_req_header("content-type", "application/json")
        |> put_private(:raw_body, "{invalid json}")
        |> post(~p"/api/v1/analyze")

      assert json_response(conn, 400)["error"] =~ "Invalid JSON"
    end
  end

  describe "concurrent requests" do
    @tag :integration
    test "handles multiple concurrent API requests", %{conn: _conn} do
      api_keys = insert_list(5, :api_key)

      tasks =
        Enum.map(api_keys, fn api_key ->
          Task.async(fn ->
            conn =
              build_conn()
              |> put_req_header("x-api-key", api_key.key)
              |> post(~p"/api/v1/analyze", %{
                "text" => "Concurrent test #{api_key.id}",
                "mode" => "lite"
              })

            json_response(conn, 200)
          end)
        end)

      results = Task.await_many(tasks, 10_000)

      assert Enum.all?(results, fn result ->
               Map.has_key?(result, "analysis")
             end)
    end

    @tag :integration
    test "handles race conditions in usage counting", %{conn: _conn} do
      workspace = insert(:workspace, usage_count: 0, monthly_quota: 100)
      api_keys = insert_list(10, :api_key, workspace: workspace)

      tasks =
        Enum.map(api_keys, fn api_key ->
          Task.async(fn ->
            build_conn()
            |> put_req_header("x-api-key", api_key.key)
            |> post(~p"/api/v1/analyze", %{"text" => "test", "mode" => "lite"})
            |> json_response(200)
          end)
        end)

      Task.await_many(tasks, 10_000)

      # Verify usage count is accurate
      updated_workspace = Repo.get!(Workspace, workspace.id)
      assert updated_workspace.usage_count == 10

      usage_events = Billing.list_workspace_usage(workspace.id)
      assert length(usage_events) == 10
    end
  end

  # Helper functions
  defp generate_webhook_signature(payload) do
    secret = Application.get_env(:sparkline, :dodo_webhook_secret)
    timestamp = System.system_time(:second)

    signature_payload = "#{timestamp}.#{Jason.encode!(payload)}"

    signature =
      :crypto.mac(:hmac, :sha256, secret, signature_payload)
      |> Base.encode16(case: :lower)

    "t=#{timestamp},v1=#{signature}"
  end
end
